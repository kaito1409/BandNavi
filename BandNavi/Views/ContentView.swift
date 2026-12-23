import SwiftUI
import MapKit
import UIKit

struct ContentView: View {
    @EnvironmentObject var navigationEngine: NavigationEngine
    @EnvironmentObject var notificationManager: NotificationManager
    @EnvironmentObject var placesStore: SavedPlacesStore
    @StateObject private var searchService = LocationSearchService()

    @State private var showSettings = false
    @State private var showSavedPlaces = false
    @State private var savedBannerText: String?
    @FocusState private var textFieldFocused: Bool

    var body: some View {
        ZStack {
            RouteMapView(
                userLocation: navigationEngine.userLocation,
                destination: navigationEngine.selectedDestination,
                routes: navigationEngine.availableRoutes,
                selectedRouteIndex: navigationEngine.selectedRouteIndex,
                isNavigating: navigationEngine.isNavigating
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                if navigationEngine.isNavigating {
                    activeNavigationTopHUD
                } else {
                    searchTopCard
                }

                if let banner = savedBannerText {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.white)
                        Text(banner)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.green.opacity(0.92)))
                }

                if let error = navigationEngine.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.white)
                        Text(error)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            navigationEngine.errorMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.white.opacity(0.85))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.red.opacity(0.92)))
                    .padding(.horizontal)
                }

                Spacer()

                if navigationEngine.isNavigating {
                    activeNavigationBottomBar
                } else if navigationEngine.selectedDestination != nil {
                    routePreviewSheet
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .sheet(isPresented: $showSettings) {
            SettingsAndGuideView()
        }
        .sheet(isPresented: $showSavedPlaces) {
            SavedPlacesView { destination in
                chooseDestination(destination)
            }
        }
        .onChange(of: navigationEngine.userLocation) { newLoc in
            if let coord = newLoc?.coordinate {
                searchService.updateRegion(center: coord)
            }
        }
    }

    // MARK: - Top Search Card (Idle / Planning)

    private var searchTopCard: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)

                    TextField("Tìm địa chỉ hoặc dán link Google Maps...", text: $searchService.queryFragment)
                        .focused($textFieldFocused)
                        .submitLabel(.search)
                        .onSubmit {
                            performDirectSearch()
                        }

                    if !searchService.queryFragment.isEmpty {
                        Button {
                            searchService.queryFragment = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(.systemBackground))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 44, height: 44)
                        .background(Color(.systemBackground))
                        .cornerRadius(14)
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                }
            }

            // Horizontal Quick Action Strip: Nhà, Công ty, Đã lưu, Dán Maps, Test Band
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        if let home = placesStore.homePlace {
                            chooseDestination(home.destinationItem)
                        } else {
                            showSavedPlaces = true
                        }
                    } label: {
                        Label("Nhà", systemImage: "house.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemBackground).opacity(0.96))
                            .foregroundColor(.blue)
                            .cornerRadius(20)
                            .shadow(color: .black.opacity(0.1), radius: 4, y: 1)
                    }

                    Button {
                        if let work = placesStore.workPlace {
                            chooseDestination(work.destinationItem)
                        } else {
                            showSavedPlaces = true
                        }
                    } label: {
                        Label("Công ty", systemImage: "briefcase.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemBackground).opacity(0.96))
                            .foregroundColor(.orange)
                            .cornerRadius(20)
                            .shadow(color: .black.opacity(0.1), radius: 4, y: 1)
                    }

                    Button {
                        showSavedPlaces = true
                    } label: {
                        Label("Đã lưu", systemImage: "star.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemBackground).opacity(0.96))
                            .foregroundColor(.purple)
                            .cornerRadius(20)
                            .shadow(color: .black.opacity(0.1), radius: 4, y: 1)
                    }

                    Button {
                        pasteFromClipboardAndSearch()
                    } label: {
                        Label("Dán Google Maps", systemImage: "doc.on.clipboard")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemBackground).opacity(0.96))
                            .foregroundColor(.teal)
                            .cornerRadius(20)
                            .shadow(color: .black.opacity(0.1), radius: 4, y: 1)
                    }

                    Button {
                        notificationManager.scheduleTestNotification(
                            delaySeconds: 5,
                            asciiOnly: navigationEngine.settings.asciiOnlyMode
                        )
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "applewatch.radiowaves.left.and.right")
                            if notificationManager.testCountdown > 0 {
                                Text("Khóa máy! \(notificationManager.testCountdown)s")
                            } else {
                                Text("Test Band (5s)")
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            notificationManager.testCountdown > 0
                                ? Color.orange
                                : Color(.systemBackground).opacity(0.96)
                        )
                        .foregroundColor(notificationManager.testCountdown > 0 ? .white : .green)
                        .cornerRadius(20)
                        .shadow(color: .black.opacity(0.1), radius: 4, y: 1)
                    }
                }
                .padding(.vertical, 2)
            }

            // Autocomplete Suggestions
            if !searchService.suggestions.isEmpty && textFieldFocused {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(searchService.suggestions, id: \.self) { suggestion in
                            Button {
                                textFieldFocused = false
                                Task {
                                    if let dest = await searchService.resolve(completion: suggestion) {
                                        chooseDestination(dest)
                                    }
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "mappin.circle.fill")
                                        .foregroundColor(.red)
                                        .font(.title3)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                        if !suggestion.subtitle.isEmpty {
                                            Text(suggestion.subtitle)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                            }
                            Divider().padding(.leading, 44)
                        }
                    }
                }
                .frame(maxHeight: 260)
                .background(Color(.systemBackground))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Route Preview Bottom Sheet

    private var routePreviewSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(navigationEngine.selectedDestination?.name ?? "")
                        .font(.headline)
                        .lineLimit(2)
                    if let sub = navigationEngine.selectedDestination?.subtitle, !sub.isEmpty {
                        Text(sub)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()

                if let dest = navigationEngine.selectedDestination {
                    Menu {
                        Button {
                            placesStore.saveFavorite(from: dest, customName: "Nhà", category: .home)
                            showSavedToast("Đã lưu làm Nhà")
                        } label: {
                            Label("Lưu làm Nhà", systemImage: "house.fill")
                        }

                        Button {
                            placesStore.saveFavorite(from: dest, customName: "Công ty", category: .work)
                            showSavedToast("Đã lưu làm Công ty")
                        } label: {
                            Label("Lưu làm Công ty", systemImage: "briefcase.fill")
                        }

                        Button {
                            placesStore.saveFavorite(from: dest, category: .favorite)
                            showSavedToast("Đã lưu vào Yêu thích")
                        } label: {
                            Label("Lưu vào Yêu thích", systemImage: "star.fill")
                        }
                    } label: {
                        Image(systemName: placesStore.isFavorite(dest) ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundColor(.orange)
                            .frame(width: 34, height: 34)
                            .background(Color.orange.opacity(0.14))
                            .clipShape(Circle())
                    }
                }

                Button {
                    navigationEngine.clearDestination()
                    searchService.queryFragment = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
            }

            Picker("Phương tiện", selection: $navigationEngine.transportMode) {
                ForEach(TransportMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.sfSymbol).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: navigationEngine.transportMode) { _ in
                Task {
                    await navigationEngine.calculateRoutes()
                }
            }

            if navigationEngine.isCalculatingRoute {
                HStack {
                    ProgressView()
                    Text("Đang tính lộ trình...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 10)
            } else if !navigationEngine.availableRoutes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(navigationEngine.availableRoutes.enumerated()), id: \.offset) { idx, route in
                            let selected = idx == navigationEngine.selectedRouteIndex
                            Button {
                                navigationEngine.selectRoute(at: idx)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(TextFormatting.formatDuration(route.expectedTravelTime))
                                        .font(.subheadline.bold())
                                    Text("\(TextFormatting.formatDistance(route.distance)) • \(route.name.isEmpty ? "Tuyến \(idx + 1)" : route.name)")
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(selected ? Color.blue : Color(.secondarySystemBackground))
                                .foregroundColor(selected ? .white : .primary)
                                .cornerRadius(12)
                            }
                        }
                    }
                }

                Button {
                    navigationEngine.startNavigation()
                } label: {
                    HStack {
                        Image(systemName: "location.north.fill")
                        Text("Bắt đầu dẫn đường sang Band")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
        .padding(.horizontal)
    }

    // MARK: - Active Navigation HUD

    private var activeNavigationTopHUD: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                Image(systemName: navigationEngine.currentDirection.sfSymbol)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 56, height: 56)
                    .background(Color.white.opacity(0.18))
                    .cornerRadius(14)

                VStack(alignment: .leading, spacing: 4) {
                    Text(TextFormatting.formatDistance(navigationEngine.distanceToNextTurn))
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text(navigationEngine.currentInstruction)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white.opacity(0.95))
                        .lineLimit(2)
                }
                Spacer()
            }
            .padding(14)
            .background(
                LinearGradient(
                    colors: navigationEngine.isOverSpeed
                        ? [Color.red, Color(red: 0.72, green: 0.08, blue: 0.08)]
                        : [Color(red: 0.05, green: 0.45, blue: 0.25), Color(red: 0.04, green: 0.34, blue: 0.20)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(18)
            .shadow(color: .black.opacity(0.22), radius: 10, y: 4)

            // Live Band 9 Pro Notification Preview Pill
            if !notificationManager.lastSentTitle.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "applewatch")
                        .foregroundColor(.blue)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Đã đẩy sang Band: \(notificationManager.lastSentTitle)")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                        Text(notificationManager.lastSentBody)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button("Gửi lại") {
                        navigationEngine.resendCurrentStepToWatch()
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.12))
                    .foregroundColor(.blue)
                    .cornerRadius(10)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.systemBackground).opacity(0.95))
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
            }
        }
        .padding(.horizontal)
    }

    private var activeNavigationBottomBar: some View {
        HStack(spacing: 10) {
            // Interactive Speed & Speed Limit Badge
            Button {
                navigationEngine.cycleQuickSpeedLimit()
            } label: {
                VStack(spacing: 1) {
                    Text("\(Int(navigationEngine.currentSpeedKmh.rounded()))")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                    Text(navigationEngine.settings.speedAlertEnabled ? "/\(navigationEngine.settings.speedLimitKmh)" : "km/h")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(navigationEngine.isOverSpeed ? .white : .primary)
                .frame(width: 52, height: 48)
                .background(navigationEngine.isOverSpeed ? Color.red : Color(.secondarySystemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(navigationEngine.isOverSpeed ? Color.red : Color.red.opacity(navigationEngine.settings.speedAlertEnabled ? 0.55 : 0), lineWidth: 2)
                )
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(TextFormatting.formatDuration(navigationEngine.remainingTime))
                    .font(.title3.bold())
                Text(TextFormatting.formatDistance(navigationEngine.remainingDistance))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button {
                navigationEngine.settings.enableVoiceVietnamese.toggle()
            } label: {
                Image(systemName: navigationEngine.settings.enableVoiceVietnamese ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.title3)
                    .foregroundColor(navigationEngine.settings.enableVoiceVietnamese ? .blue : .secondary)
                    .frame(width: 42, height: 42)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
            }

            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.title3)
                    .foregroundColor(.primary)
                    .frame(width: 42, height: 42)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
            }

            Button {
                navigationEngine.stopNavigation()
            } label: {
                Text("Dừng")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .padding(.horizontal)
    }

    // MARK: - Actions

    private func chooseDestination(_ destination: DestinationItem) {
        textFieldFocused = false
        searchService.queryFragment = destination.name
        searchService.suggestions = []
        placesStore.recordRecent(destination)
        navigationEngine.selectDestination(destination)
    }

    private func performDirectSearch() {
        let query = searchService.queryFragment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        textFieldFocused = false
        Task {
            if let dest = await searchService.searchDirect(query: query, near: navigationEngine.userLocation?.coordinate) {
                chooseDestination(dest)
            } else {
                navigationEngine.errorMessage = "Không tìm thấy địa điểm hoặc không đọc được link Google Maps."
            }
        }
    }

    private func pasteFromClipboardAndSearch() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !clip.isEmpty else {
            navigationEngine.errorMessage = "Bộ nhớ tạm đang trống. Hãy copy link từ Google Maps trước."
            return
        }
        searchService.queryFragment = clip
        performDirectSearch()
    }

    private func showSavedToast(_ text: String) {
        savedBannerText = text
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if savedBannerText == text {
                savedBannerText = nil
            }
        }
    }
}
