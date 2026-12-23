import Foundation
import CoreLocation
import MapKit

@MainActor
final class NavigationEngine: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var userLocation: CLLocation?
    @Published var authStatus: CLAuthorizationStatus = .notDetermined
    @Published var selectedDestination: DestinationItem?
    @Published var availableRoutes: [MKRoute] = []
    @Published var selectedRouteIndex: Int = 0
    @Published var transportMode: TransportMode = .driving
    @Published var isCalculatingRoute: Bool = false
    @Published var isNavigating: Bool = false
    @Published var errorMessage: String?

    @Published var currentDirection: TurnDirection = .straight
    @Published var currentInstruction: String = ""
    @Published var distanceToNextTurn: CLLocationDistance = 0
    @Published var remainingDistance: CLLocationDistance = 0
    @Published var remainingTime: TimeInterval = 0
    @Published var currentSpeedKmh: Double = 0
    @Published var isOverSpeed: Bool = false
    @Published var offRouteCount: Int = 0

    @Published var settings: NavigationSettings = NavigationSettings.load() {
        didSet {
            settings.save()
        }
    }

    var activeRoute: MKRoute? {
        guard availableRoutes.indices.contains(selectedRouteIndex) else { return nil }
        return availableRoutes[selectedRouteIndex]
    }

    private let locationManager = CLLocationManager()

    // Route tracking structures
    private var routeMapPoints: [MKMapPoint] = []
    private var cumulativeDistances: [CLLocationDistance] = []
    private var totalRouteDistance: CLLocationDistance = 0
    private var stepNodes: [RouteStepNode] = []
    private var lastMatchedSegmentIndex: Int = 0
    private var firedAlertKeys: Set<String> = []
    private var lastStraightReminderProgress: CLLocationDistance = 0
    private var lastRerouteDate: Date = .distantPast
    private var hasArrived: Bool = false

    // Speed limit alert state
    private var consecutiveOverSpeedSamples: Int = 0
    private var lastSpeedAlertDate: Date = .distantPast

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 5
        locationManager.activityType = .automotiveNavigation
        authStatus = locationManager.authorizationStatus
    }

    func requestLocationPermission() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.startUpdatingLocation()
        default:
            break
        }
    }

    func requestAlwaysAuthorizationIfNeeded() {
        if locationManager.authorizationStatus == .authorizedWhenInUse {
            locationManager.requestAlwaysAuthorization()
        }
    }

    func selectDestination(_ destination: DestinationItem) {
        selectedDestination = destination
        errorMessage = nil
        Task {
            await calculateRoutes()
        }
    }

    func clearDestination() {
        stopNavigation()
        selectedDestination = nil
        availableRoutes = []
        selectedRouteIndex = 0
        errorMessage = nil
    }

    func calculateRoutes() async {
        guard let destination = selectedDestination else { return }
        guard let originLocation = userLocation else {
            errorMessage = "Đang chờ tín hiệu GPS... Hãy cấp quyền vị trí và thử lại."
            requestLocationPermission()
            return
        }

        isCalculatingRoute = true
        errorMessage = nil
        defer { isCalculatingRoute = false }

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: originLocation.coordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.coordinate))
        request.transportType = transportMode.mkTransportType
        request.requestsAlternateRoutes = true

        let directions = MKDirections(request: request)
        do {
            let response = try await directions.calculate()
            guard !response.routes.isEmpty else {
                errorMessage = "Không tìm thấy tuyến đường phù hợp."
                availableRoutes = []
                return
            }
            availableRoutes = response.routes.sorted { $0.expectedTravelTime < $1.expectedTravelTime }
            selectedRouteIndex = 0
            prepareRouteGeometry(for: availableRoutes[0])
        } catch {
            errorMessage = "Lỗi tìm đường: \(error.localizedDescription)"
            availableRoutes = []
        }
    }

    func selectRoute(at index: Int) {
        guard availableRoutes.indices.contains(index) else { return }
        selectedRouteIndex = index
        prepareRouteGeometry(for: availableRoutes[index])
    }

    func startNavigation() {
        guard let route = activeRoute, let destination = selectedDestination else { return }

        NotificationManager.shared.requestPermission()
        requestAlwaysAuthorizationIfNeeded()

        prepareRouteGeometry(for: route)
        isNavigating = true
        hasArrived = false
        offRouteCount = 0
        isOverSpeed = false
        consecutiveOverSpeedSamples = 0
        lastSpeedAlertDate = .distantPast
        firedAlertKeys.removeAll()
        lastMatchedSegmentIndex = 0
        lastStraightReminderProgress = 0

        enableBackgroundTracking(true)

        let totalDistText = TextFormatting.formatDistance(route.distance)
        let etaText = TextFormatting.formatDuration(route.expectedTravelTime)
        let firstStepText = stepNodes.first?.instruction ?? "Đi theo tuyến đường"
        let firstDirection = stepNodes.first?.direction ?? .straight

        currentDirection = firstDirection
        currentInstruction = firstStepText
        remainingDistance = route.distance
        remainingTime = route.expectedTravelTime
        distanceToNextTurn = stepNodes.first?.startDistanceAlongRoute ?? route.distance

        NotificationManager.shared.sendTurnNotification(
            title: "\(firstDirection.emoji) Bắt đầu • \(totalDistText) (\(etaText))",
            body: "\(destination.name) — \(firstStepText)",
            speakText: "Bắt đầu dẫn đường đến \(destination.name), khoảng cách \(totalDistText). \(firstStepText)",
            clearPrevious: settings.clearPreviousNotification,
            speak: settings.enableVoiceVietnamese,
            asciiOnly: settings.asciiOnlyMode
        )
    }

    func stopNavigation() {
        guard isNavigating else { return }
        isNavigating = false
        offRouteCount = 0
        isOverSpeed = false
        consecutiveOverSpeedSamples = 0
        enableBackgroundTracking(false)
    }

    func resendCurrentStepToWatch() {
        guard isNavigating else { return }
        let distText = TextFormatting.formatDistance(distanceToNextTurn)
        NotificationManager.shared.sendTurnNotification(
            title: "\(currentDirection.emoji) \(distText) • \(currentDirection.shortLabel)",
            body: currentInstruction,
            speakText: "Còn \(distText), \(currentInstruction)",
            clearPrevious: settings.clearPreviousNotification,
            speak: settings.enableVoiceVietnamese,
            asciiOnly: settings.asciiOnlyMode
        )
    }

    func cycleQuickSpeedLimit() {
        let presets = [40, 50, 60, 70, 80]
        if let idx = presets.firstIndex(of: settings.speedLimitKmh) {
            settings.speedLimitKmh = presets[(idx + 1) % presets.count]
        } else {
            settings.speedLimitKmh = 50
        }
        settings.speedAlertEnabled = true
        consecutiveOverSpeedSamples = 0
    }

    private func enableBackgroundTracking(_ enabled: Bool) {
        let authorized = authStatus == .authorizedAlways || authStatus == .authorizedWhenInUse
        guard authorized else { return }
        locationManager.allowsBackgroundLocationUpdates = enabled
        locationManager.pausesLocationUpdatesAutomatically = !enabled
        locationManager.showsBackgroundLocationIndicator = enabled
        locationManager.startUpdatingLocation()
    }

    private func prepareRouteGeometry(for route: MKRoute) {
        routeMapPoints.removeAll()
        cumulativeDistances.removeAll()
        stepNodes.removeAll()

        var runningDistance: CLLocationDistance = 0
        var nodeCounter = 0

        for (index, step) in route.steps.enumerated() {
            let stepStartDist = runningDistance
            let pointCount = step.polyline.pointCount
            let points = step.polyline.points()
            var stepStartCoord: CLLocationCoordinate2D?

            for p in 0..<pointCount {
                let mp = points[p]
                if p == 0 {
                    stepStartCoord = mp.coordinate
                }
                if let last = routeMapPoints.last {
                    let segDist = last.distance(to: mp)
                    if segDist > 0.5 {
                        runningDistance += segDist
                        routeMapPoints.append(mp)
                        cumulativeDistances.append(runningDistance)
                    }
                } else {
                    routeMapPoints.append(mp)
                    cumulativeDistances.append(0)
                }
            }

            let trimmed = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let coord = stepStartCoord {
                if index == 0 && route.steps.count > 1 && stepStartDist < 5 {
                    continue
                }
                let dir = TurnDirection.detect(from: trimmed)
                stepNodes.append(
                    RouteStepNode(
                        id: nodeCounter,
                        stepIndex: index,
                        startDistanceAlongRoute: stepStartDist,
                        coordinate: coord,
                        instruction: trimmed,
                        direction: dir
                    )
                )
                nodeCounter += 1
            }
        }

        totalRouteDistance = max(runningDistance, route.distance)

        if let dest = selectedDestination {
            let alreadyHasArrive = stepNodes.last?.direction == .arrive
            if !alreadyHasArrive {
                stepNodes.append(
                    RouteStepNode(
                        id: nodeCounter,
                        stepIndex: route.steps.count,
                        startDistanceAlongRoute: totalRouteDistance,
                        coordinate: dest.coordinate,
                        instruction: "Đến \(dest.name)",
                        direction: .arrive
                    )
                )
            }
        }
    }

    private func processLocationUpdate(_ location: CLLocation) {
        userLocation = location
        let validSpeedKmh = location.speed >= 0 ? location.speed * 3.6 : 0
        currentSpeedKmh = validSpeedKmh

        guard isNavigating, !hasArrived, routeMapPoints.count >= 2, let route = activeRoute else {
            isOverSpeed = false
            return
        }

        // Ignore very inaccurate GPS jumps
        if location.horizontalAccuracy < 0 || location.horizontalAccuracy > 80 {
            return
        }

        // Evaluate speed limit alert (only with reliable GPS fix <= 40m)
        evaluateSpeedAlert(speedKmh: validSpeedKmh, horizontalAccuracy: location.horizontalAccuracy)

        let projection = projectOntoRoute(location.coordinate)
        let progress = projection.progressMeters
        let crossTrack = projection.crossTrackMeters

        let remaining = max(0, totalRouteDistance - progress)
        remainingDistance = remaining

        if totalRouteDistance > 0 {
            let ratio = remaining / totalRouteDistance
            remainingTime = route.expectedTravelTime * ratio
        }

        // Check arrival
        if let dest = selectedDestination {
            let directToDest = location.distance(from: CLLocation(latitude: dest.coordinate.latitude, longitude: dest.coordinate.longitude))
            if remaining < 28 || (directToDest < 25 && progress > totalRouteDistance * 0.65) {
                hasArrived = true
                currentDirection = .arrive
                currentInstruction = "Đã đến \(dest.name)"
                distanceToNextTurn = 0
                remainingDistance = 0
                remainingTime = 0

                NotificationManager.shared.sendTurnNotification(
                    title: "🏁 Đã đến nơi!",
                    body: dest.name,
                    speakText: "Bạn đã đến \(dest.name)",
                    clearPrevious: settings.clearPreviousNotification,
                    speak: settings.enableVoiceVietnamese,
                    asciiOnly: settings.asciiOnlyMode
                )
                stopNavigation()
                return
            }
        }

        // Check off-route and trigger rerouting
        if crossTrack > 70 {
            offRouteCount += 1
            if offRouteCount >= 3 && Date().timeIntervalSince(lastRerouteDate) > 18 {
                lastRerouteDate = Date()
                offRouteCount = 0
                Task {
                    await handleAutoReroute()
                }
                return
            }
        } else {
            offRouteCount = 0
        }

        // Locate next upcoming maneuver step
        guard let nextNode = stepNodes.first(where: { $0.startDistanceAlongRoute > progress - 8 }) ?? stepNodes.last else {
            return
        }

        let distToTurn = max(0, nextNode.startDistanceAlongRoute - progress)
        currentDirection = nextNode.direction
        currentInstruction = nextNode.instruction
        distanceToNextTurn = distToTurn

        // Trigger threshold alerts (300m, 100m, 35m)
        evaluateTurnAlerts(for: nextNode, distanceToTurn: distToTurn)

        // Optional straight-segment periodic reminder every 1km
        if settings.straightReminderEveryKm && distToTurn > 500 && (progress - lastStraightReminderProgress) >= 1000 {
            lastStraightReminderProgress = progress
            let distText = TextFormatting.formatDistance(distToTurn)
            NotificationManager.shared.sendTurnNotification(
                title: "⬆️ Đi thẳng • \(distText) nữa \(nextNode.direction.shortLabel.lowercased())",
                body: nextNode.instruction,
                speakText: "Tiếp tục đi thẳng, còn \(distText) nữa \(nextNode.direction.shortLabel)",
                clearPrevious: settings.clearPreviousNotification,
                speak: settings.enableVoiceVietnamese,
                asciiOnly: settings.asciiOnlyMode
            )
        }
    }

    private func evaluateSpeedAlert(speedKmh: Double, horizontalAccuracy: CLLocationAccuracy) {
        guard settings.speedAlertEnabled, transportMode == .driving, horizontalAccuracy <= 40 else {
            isOverSpeed = false
            consecutiveOverSpeedSamples = 0
            return
        }

        let triggerSpeed = Double(settings.speedLimitKmh + settings.speedAlertToleranceKmh)
        if speedKmh >= triggerSpeed {
            isOverSpeed = true
            consecutiveOverSpeedSamples += 1

            let cooldown = TimeInterval(max(10, settings.speedAlertCooldownSeconds))
            if consecutiveOverSpeedSamples >= 2 && Date().timeIntervalSince(lastSpeedAlertDate) >= cooldown {
                lastSpeedAlertDate = Date()
                let roundedSpeed = Int(speedKmh.rounded())
                NotificationManager.shared.sendTurnNotification(
                    title: "⚠️ QUÁ TỐC ĐỘ • \(roundedSpeed) km/h",
                    body: "Giới hạn đã cài: \(settings.speedLimitKmh) km/h — Giảm ga!",
                    speakText: "Cảnh báo quá tốc độ, \(roundedSpeed) ki lô mét trên giờ, giới hạn \(settings.speedLimitKmh)",
                    clearPrevious: settings.clearPreviousNotification,
                    speak: settings.enableVoiceVietnamese,
                    asciiOnly: settings.asciiOnlyMode
                )
            }
        } else {
            isOverSpeed = false
            consecutiveOverSpeedSamples = 0
        }
    }

    private func evaluateTurnAlerts(for node: RouteStepNode, distanceToTurn: CLLocationDistance) {
        let thresholds = settings.activeThresholds
        var triggeredThreshold: Int?

        for threshold in thresholds {
            if distanceToTurn <= Double(threshold) {
                triggeredThreshold = threshold
            }
        }

        guard let targetThreshold = triggeredThreshold else { return }
        let key = "\(node.stepIndex)-\(targetThreshold)"
        guard !firedAlertKeys.contains(key) else { return }

        for threshold in thresholds where threshold >= targetThreshold {
            firedAlertKeys.insert("\(node.stepIndex)-\(threshold)")
        }

        lastStraightReminderProgress = max(0, node.startDistanceAlongRoute - distanceToTurn)

        let distText = TextFormatting.formatDistance(distanceToTurn)
        let title: String
        let speakText: String

        if node.direction == .arrive {
            title = "🏁 \(distText) • Sắp đến nơi"
            speakText = "Còn \(distText) là đến \(node.instruction)"
        } else if targetThreshold <= 45 {
            title = "\(node.direction.emoji) \(node.direction.shortLabel.uppercased()) NGAY! (\(distText))"
            speakText = "\(node.direction.shortLabel) ngay. \(node.instruction)"
        } else {
            title = "\(node.direction.emoji) \(distText) • \(node.direction.shortLabel)"
            speakText = "Sau \(distText), \(node.instruction)"
        }

        NotificationManager.shared.sendTurnNotification(
            title: title,
            body: node.instruction,
            speakText: speakText,
            clearPrevious: settings.clearPreviousNotification,
            speak: settings.enableVoiceVietnamese,
            asciiOnly: settings.asciiOnlyMode
        )
    }

    private func handleAutoReroute() async {
        NotificationManager.shared.sendTurnNotification(
            title: "🔄 Lệch đường • Đang tính lại...",
            body: selectedDestination?.name ?? "Tìm lộ trình mới",
            speakText: "Bạn đã đi lệch tuyến, đang tính lại đường",
            clearPrevious: settings.clearPreviousNotification,
            speak: settings.enableVoiceVietnamese,
            asciiOnly: settings.asciiOnlyMode
        )

        await calculateRoutes()
        if let newRoute = activeRoute, isNavigating {
            prepareRouteGeometry(for: newRoute)
            firedAlertKeys.removeAll()
            lastMatchedSegmentIndex = 0
            lastStraightReminderProgress = 0

            if let first = stepNodes.first {
                let distText = TextFormatting.formatDistance(first.startDistanceAlongRoute)
                NotificationManager.shared.sendTurnNotification(
                    title: "\(first.direction.emoji) Lộ trình mới • \(distText)",
                    body: first.instruction,
                    speakText: "Đã có đường mới. Sau \(distText), \(first.instruction)",
                    clearPrevious: settings.clearPreviousNotification,
                    speak: settings.enableVoiceVietnamese,
                    asciiOnly: settings.asciiOnlyMode
                )
            }
        }
    }

    private func projectOntoRoute(_ coordinate: CLLocationCoordinate2D) -> (progressMeters: CLLocationDistance, crossTrackMeters: CLLocationDistance) {
        let userMP = MKMapPoint(coordinate)
        let segCount = routeMapPoints.count - 1
        guard segCount > 0 else { return (0, 0) }

        let searchStart = max(0, lastMatchedSegmentIndex - 5)
        let searchEnd = min(segCount - 1, lastMatchedSegmentIndex + 60)

        var best = bestProjection(for: userMP, in: searchStart...searchEnd)
        if best.crossTrack > 85 {
            let fullBest = bestProjection(for: userMP, in: 0...(segCount - 1))
            if fullBest.crossTrack < best.crossTrack {
                best = fullBest
            }
        }

        lastMatchedSegmentIndex = best.segIndex
        return (best.progress, best.crossTrack)
    }

    private func bestProjection(
        for point: MKMapPoint,
        in range: ClosedRange<Int>
    ) -> (segIndex: Int, progress: CLLocationDistance, crossTrack: CLLocationDistance) {
        var bestIdx = range.lowerBound
        var bestDist = CLLocationDistance.greatestFiniteMagnitude
        var bestProgress: CLLocationDistance = 0

        for i in range {
            let a = routeMapPoints[i]
            let b = routeMapPoints[i + 1]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let lenSq = dx * dx + dy * dy

            let t: Double
            if lenSq <= 0.0001 {
                t = 0
            } else {
                t = max(0, min(1, ((point.x - a.x) * dx + (point.y - a.y) * dy) / lenSq))
            }

            let projected = MKMapPoint(x: a.x + t * dx, y: a.y + t * dy)
            let dist = point.distance(to: projected)
            if dist < bestDist {
                bestDist = dist
                bestIdx = i
                let segMeters = a.distance(to: b)
                bestProgress = cumulativeDistances[i] + t * segMeters
            }
        }

        return (bestIdx, bestProgress, bestDist)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            self.authStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.locationManager.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor [weak self] in
            self?.processLocationUpdate(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.errorMessage = "Không lấy được GPS: \(error.localizedDescription)"
        }
    }
}
