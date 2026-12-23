import SwiftUI

struct SavedPlacesView: View {
    @EnvironmentObject var placesStore: SavedPlacesStore
    @EnvironmentObject var navigationEngine: NavigationEngine
    @Environment(\.dismiss) private var dismiss

    let onSelectPlace: (DestinationItem) -> Void

    @State private var showSaveCurrentAlert = false
    @State private var customPlaceName = ""
    @State private var saveCategory: PlaceCategory = .favorite

    var body: some View {
        NavigationStack {
            List {
                // Quick-save current GPS location
                if navigationEngine.userLocation != nil {
                    Section("Lưu nhanh vị trí hiện tại (GPS)") {
                        HStack(spacing: 10) {
                            Button {
                                if let loc = navigationEngine.userLocation {
                                    placesStore.saveCurrentLocation(loc, name: "Nhà", category: .home)
                                }
                            } label: {
                                Label("Lưu làm Nhà", systemImage: "house.fill")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.blue.opacity(0.12))
                                    .foregroundColor(.blue)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)

                            Button {
                                if let loc = navigationEngine.userLocation {
                                    placesStore.saveCurrentLocation(loc, name: "Công ty", category: .work)
                                }
                            } label: {
                                Label("Lưu Công ty", systemImage: "briefcase.fill")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.orange.opacity(0.12))
                                    .foregroundColor(.orange)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)

                            Button {
                                customPlaceName = ""
                                saveCategory = .favorite
                                showSaveCurrentAlert = true
                            } label: {
                                Label("Yêu thích", systemImage: "star.fill")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.yellow.opacity(0.2))
                                    .foregroundColor(.orange)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 2)
                    }
                }

                // Home & Work
                Section("Điểm cố định") {
                    fixedSlotRow(title: "Nhà", icon: "house.fill", color: .blue, place: placesStore.homePlace)
                    fixedSlotRow(title: "Công ty", icon: "briefcase.fill", color: .orange, place: placesStore.workPlace)
                }

                // Other Favorites
                Section("Địa điểm yêu thích") {
                    if placesStore.otherFavorites.isEmpty {
                        Text("Chưa có địa điểm yêu thích. Tìm địa điểm rồi bấm nút ngôi sao ⭐ để lưu.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(placesStore.otherFavorites) { place in
                            placeRow(place: place, iconColor: .yellow)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        placesStore.removeFavorite(place)
                                    } label: {
                                        Label("Xóa", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }

                // Recent History
                Section {
                    if placesStore.recents.isEmpty {
                        Text("Chưa có lịch sử tìm kiếm gần đây.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(placesStore.recents) { place in
                            placeRow(place: place, iconColor: .gray)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        placesStore.removeRecent(place)
                                    } label: {
                                        Label("Xóa", systemImage: "trash")
                                    }
                                }
                        }
                    }
                } header: {
                    HStack {
                        Text("Tìm kiếm gần đây")
                        Spacer()
                        if !placesStore.recents.isEmpty {
                            Button("Xóa hết") {
                                placesStore.clearRecents()
                            }
                            .font(.caption)
                        }
                    }
                }
            }
            .navigationTitle("Địa điểm đã lưu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .alert("Lưu vị trí hiện tại", isPresented: $showSaveCurrentAlert) {
                TextField("Tên địa điểm (VD: Quán cà phê quen)", text: $customPlaceName)
                Button("Hủy", role: .cancel) {}
                Button("Lưu") {
                    if let loc = navigationEngine.userLocation {
                        let name = customPlaceName.trimmingCharacters(in: .whitespacesAndNewlines)
                        placesStore.saveCurrentLocation(
                            loc,
                            name: name.isEmpty ? "Điểm yêu thích" : name,
                            category: saveCategory
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func fixedSlotRow(title: String, icon: String, color: Color, place: SavedPlace?) -> some View {
        if let place = place {
            placeRow(place: place, iconColor: color)
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        placesStore.removeFavorite(place)
                    } label: {
                        Label("Xóa", systemImage: "trash")
                    }
                }
        } else {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(color.opacity(0.6))
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text("Chưa thiết lập — hãy tìm địa chỉ hoặc lưu GPS hiện tại")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func placeRow(place: SavedPlace, iconColor: Color) -> some View {
        Button {
            onSelectPlace(place.destinationItem)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: place.category.sfSymbol)
                    .foregroundColor(iconColor)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    if !place.subtitle.isEmpty {
                        Text(place.subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                    .foregroundColor(.green)
                    .font(.title3)
            }
            .padding(.vertical, 2)
        }
    }
}
