import Foundation
import MapKit

@MainActor
final class LocationSearchService: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var queryFragment: String = "" {
        didSet {
            let trimmed = queryFragment.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                suggestions = []
            } else {
                completer.queryFragment = trimmed
            }
        }
    }
    @Published var suggestions: [MKLocalSearchCompletion] = []
    @Published var isSearching: Bool = false

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func updateRegion(center: CLLocationCoordinate2D) {
        completer.region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: 30_000,
            longitudinalMeters: 30_000
        )
    }

    func resolve(completion: MKLocalSearchCompletion) async -> DestinationItem? {
        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: request)
        do {
            let response = try await search.start()
            guard let item = response.mapItems.first else { return nil }
            return DestinationItem(
                name: item.name ?? completion.title,
                subtitle: completion.subtitle.isEmpty ? (item.placemark.title ?? "") : completion.subtitle,
                coordinate: item.placemark.coordinate
            )
        } catch {
            return nil
        }
    }

    func searchDirect(query: String, near coordinate: CLLocationCoordinate2D?) async -> DestinationItem? {
        isSearching = true
        defer { isSearching = false }

        // First try parsing as Google Maps link or direct coordinates
        if let parsed = await GoogleMapsLinkParser.parse(query) {
            return parsed
        }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let coordinate = coordinate {
            request.region = MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 40_000,
                longitudinalMeters: 40_000
            )
        }

        let search = MKLocalSearch(request: request)
        do {
            let response = try await search.start()
            guard let item = response.mapItems.first else { return nil }
            return DestinationItem(
                name: item.name ?? query,
                subtitle: item.placemark.title ?? "",
                coordinate: item.placemark.coordinate
            )
        } catch {
            return nil
        }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor [weak self] in
            self?.suggestions = Array(results.prefix(8))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.suggestions = []
        }
    }
}
