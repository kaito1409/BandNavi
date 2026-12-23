import Foundation
import CoreLocation

@MainActor
final class SavedPlacesStore: ObservableObject {
    @Published var favorites: [SavedPlace] = []
    @Published var recents: [SavedPlace] = []

    private let favoritesKey = "BandNavi.SavedFavorites.v1"
    private let recentsKey = "BandNavi.RecentPlaces.v1"
    private let maxRecents = 12

    init() {
        load()
    }

    var homePlace: SavedPlace? {
        favorites.first(where: { $0.category == .home })
    }

    var workPlace: SavedPlace? {
        favorites.first(where: { $0.category == .work })
    }

    var otherFavorites: [SavedPlace] {
        favorites.filter { $0.category == .favorite }
    }

    func saveFavorite(from destination: DestinationItem, customName: String? = nil, category: PlaceCategory) {
        let finalName: String
        if let custom = customName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            finalName = custom
        } else {
            finalName = destination.name
        }

        if category == .home || category == .work {
            favorites.removeAll { $0.category == category }
        } else {
            favorites.removeAll { isSamePlace($0, destination) && $0.category == .favorite }
        }

        let place = SavedPlace(
            name: finalName,
            subtitle: destination.subtitle,
            coordinate: destination.coordinate,
            category: category,
            updatedAt: Date()
        )
        favorites.insert(place, at: 0)
        persist()
    }

    func saveCurrentLocation(_ location: CLLocation, name: String, category: PlaceCategory) {
        let subtitle = String(format: "%.5f, %.5f", location.coordinate.latitude, location.coordinate.longitude)
        let dest = DestinationItem(name: name, subtitle: subtitle, coordinate: location.coordinate)
        saveFavorite(from: dest, customName: name, category: category)
    }

    func removeFavorite(_ place: SavedPlace) {
        favorites.removeAll { $0.id == place.id }
        persist()
    }

    func isFavorite(_ destination: DestinationItem) -> Bool {
        favorites.contains { isSamePlace($0, destination) }
    }

    func recordRecent(_ destination: DestinationItem) {
        recents.removeAll { isSamePlace($0, destination) }
        let entry = SavedPlace(
            name: destination.name,
            subtitle: destination.subtitle,
            coordinate: destination.coordinate,
            category: .recent,
            updatedAt: Date()
        )
        recents.insert(entry, at: 0)
        if recents.count > maxRecents {
            recents = Array(recents.prefix(maxRecents))
        }
        persist()
    }

    func removeRecent(_ place: SavedPlace) {
        recents.removeAll { $0.id == place.id }
        persist()
    }

    func clearRecents() {
        recents.removeAll()
        persist()
    }

    private func isSamePlace(_ saved: SavedPlace, _ dest: DestinationItem) -> Bool {
        let a = CLLocation(latitude: saved.latitude, longitude: saved.longitude)
        let b = CLLocation(latitude: dest.coordinate.latitude, longitude: dest.coordinate.longitude)
        return a.distance(from: b) < 50
    }

    private func load() {
        if let favData = UserDefaults.standard.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([SavedPlace].self, from: favData) {
            favorites = decoded
        }
        if let recData = UserDefaults.standard.data(forKey: recentsKey),
           let decoded = try? JSONDecoder().decode([SavedPlace].self, from: recData) {
            recents = decoded
        }
    }

    private func persist() {
        if let favData = try? JSONEncoder().encode(favorites) {
            UserDefaults.standard.set(favData, forKey: favoritesKey)
        }
        if let recData = try? JSONEncoder().encode(recents) {
            UserDefaults.standard.set(recData, forKey: recentsKey)
        }
    }
}
