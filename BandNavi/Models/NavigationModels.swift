import Foundation
import CoreLocation
import MapKit

enum TurnDirection: String, Codable {
    case straight
    case left
    case right
    case slightLeft
    case slightRight
    case uTurn
    case roundabout
    case arrive

    var emoji: String {
        switch self {
        case .straight: return "⬆️"
        case .left: return "⬅️"
        case .right: return "➡️"
        case .slightLeft: return "↖️"
        case .slightRight: return "↗️"
        case .uTurn: return "↩️"
        case .roundabout: return "🔄"
        case .arrive: return "🏁"
        }
    }

    var sfSymbol: String {
        switch self {
        case .straight: return "arrow.up"
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        case .slightLeft: return "arrow.up.left"
        case .slightRight: return "arrow.up.right"
        case .uTurn: return "arrow.uturn.down"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .arrive: return "flag.checkered"
        }
    }

    var shortLabel: String {
        switch self {
        case .straight: return "Đi thẳng"
        case .left: return "Rẽ trái"
        case .right: return "Rẽ phải"
        case .slightLeft: return "Chếch trái"
        case .slightRight: return "Chếch phải"
        case .uTurn: return "Quay đầu"
        case .roundabout: return "Vòng xoay"
        case .arrive: return "Đến nơi"
        }
    }

    static func detect(from instruction: String) -> TurnDirection {
        let lower = instruction.lowercased()

        if lower.contains("đích") || lower.contains("đến nơi") || lower.contains("điểm đến") ||
            lower.contains("arrive") || lower.contains("destination") {
            return .arrive
        }
        if lower.contains("quay đầu") || lower.contains("u-turn") || lower.contains("u turn") {
            return .uTurn
        }
        if lower.contains("vòng xoay") || lower.contains("vòng xuyến") || lower.contains("bùng binh") ||
            lower.contains("roundabout") || lower.contains("traffic circle") {
            return .roundabout
        }
        if lower.contains("chếch trái") || lower.contains("nhẹ sang trái") || lower.contains("slight left") || lower.contains("keep left") {
            return .slightLeft
        }
        if lower.contains("chếch phải") || lower.contains("nhẹ sang phải") || lower.contains("slight right") || lower.contains("keep right") {
            return .slightRight
        }
        if lower.contains("trái") || lower.contains("left") {
            return .left
        }
        if lower.contains("phải") || lower.contains("right") {
            return .right
        }
        return .straight
    }
}

enum TransportMode: String, CaseIterable, Identifiable {
    case driving
    case walking

    var id: String { rawValue }

    var title: String {
        switch self {
        case .driving: return "Xe máy / Ô tô"
        case .walking: return "Đi bộ"
        }
    }

    var sfSymbol: String {
        switch self {
        case .driving: return "car.fill"
        case .walking: return "figure.walk"
        }
    }

    var mkTransportType: MKDirectionsTransportType {
        switch self {
        case .driving: return .automobile
        case .walking: return .walking
        }
    }
}

enum PlaceCategory: String, Codable, CaseIterable, Identifiable {
    case home
    case work
    case favorite
    case recent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Nhà"
        case .work: return "Công ty"
        case .favorite: return "Yêu thích"
        case .recent: return "Gần đây"
        }
    }

    var sfSymbol: String {
        switch self {
        case .home: return "house.fill"
        case .work: return "briefcase.fill"
        case .favorite: return "star.fill"
        case .recent: return "clock.arrow.circlepath"
        }
    }
}

struct SavedPlace: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var subtitle: String
    var latitude: Double
    var longitude: Double
    var category: PlaceCategory
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        subtitle: String,
        coordinate: CLLocationCoordinate2D,
        category: PlaceCategory,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.category = category
        self.updatedAt = updatedAt
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var destinationItem: DestinationItem {
        DestinationItem(name: name, subtitle: subtitle, coordinate: coordinate)
    }
}

struct DestinationItem: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let subtitle: String
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: DestinationItem, rhs: DestinationItem) -> Bool {
        lhs.id == rhs.id
    }
}

struct RouteStepNode: Identifiable {
    let id: Int
    let stepIndex: Int
    let startDistanceAlongRoute: CLLocationDistance
    let coordinate: CLLocationCoordinate2D
    let instruction: String
    let direction: TurnDirection
}

struct NavigationSettings: Codable, Equatable {
    var alertAt300m: Bool = true
    var alertAt100m: Bool = true
    var alertAt35m: Bool = true
    var clearPreviousNotification: Bool = true
    var enableVoiceVietnamese: Bool = false
    var asciiOnlyMode: Bool = false
    var straightReminderEveryKm: Bool = false

    // Speed limit alert settings
    var speedAlertEnabled: Bool = true
    var speedLimitKmh: Int = 50
    var speedAlertCooldownSeconds: Int = 25
    var speedAlertToleranceKmh: Int = 3

    var activeThresholds: [Int] {
        var list: [Int] = []
        if alertAt300m { list.append(300) }
        if alertAt100m { list.append(100) }
        if alertAt35m { list.append(35) }
        if list.isEmpty { list.append(80) }
        return list.sorted(by: >)
    }

    private static let storageKey = "BandNavi.Settings.v2"

    static func load() -> NavigationSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(NavigationSettings.self, from: data) else {
            return NavigationSettings()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

enum TextFormatting {
    static func formatDistance(_ meters: CLLocationDistance) -> String {
        let clamped = max(0, meters)
        if clamped < 50 {
            let rounded = max(5, Int((clamped / 5.0).rounded()) * 5)
            return "\(rounded)m"
        } else if clamped < 1000 {
            let rounded = Int((clamped / 10.0).rounded()) * 10
            return "\(rounded)m"
        } else {
            let km = clamped / 1000.0
            if km < 10 {
                return String(format: "%.1f km", km)
            } else {
                return String(format: "%.0f km", km)
            }
        }
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(1, Int((seconds / 60.0).rounded()))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return "\(hours)g \(minutes)p"
        }
        return "\(minutes) phút"
    }

    static func toASCII(_ input: String) -> String {
        let replaced = input
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
        return replaced.folding(options: .diacriticInsensitive, locale: Locale(identifier: "vi_VN"))
    }
}
