import Foundation
import CoreLocation

enum GoogleMapsLinkParser {
    static func parse(_ rawInput: String) async -> DestinationItem? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Direct "lat, lng" input
        if let directCoord = extractDirectCoordinates(from: trimmed) {
            return DestinationItem(
                name: "Điểm tọa độ",
                subtitle: String(format: "%.5f, %.5f", directCoord.latitude, directCoord.longitude),
                coordinate: directCoord
            )
        }

        // 2. Extract URL if present (Google Maps share text often includes name + link)
        guard let url = extractFirstURL(from: trimmed) else { return nil }
        let labelHint = extractLabelHint(from: trimmed, excluding: url.absoluteString)

        // Check coordinates directly in the initial URL
        if let coord = extractCoordinatesFromURLString(url.absoluteString) {
            let placeName = extractPlaceName(from: url.absoluteString) ?? labelHint ?? "Điểm từ Google Maps"
            return DestinationItem(
                name: placeName,
                subtitle: String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                coordinate: coord
            )
        }

        // 3. Expand shortened links (maps.app.goo.gl, goo.gl/maps)
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let finalURL = response.url?.absoluteString,
               let coord = extractCoordinatesFromURLString(finalURL) {
                let placeName = extractPlaceName(from: finalURL) ?? labelHint ?? "Điểm từ Google Maps"
                return DestinationItem(
                    name: placeName,
                    subtitle: String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                    coordinate: coord
                )
            }

            if let html = String(data: data, encoding: .utf8),
               let coord = extractCoordinatesFromURLString(html) {
                let placeName = labelHint ?? "Điểm từ Google Maps"
                return DestinationItem(
                    name: placeName,
                    subtitle: String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                    coordinate: coord
                )
            }
        } catch {
            return nil
        }

        return nil
    }

    private static func extractFirstURL(from text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        return matches.first?.url
    }

    private static func extractLabelHint(from text: String, excluding urlString: String) -> String? {
        let cleaned = text
            .replacingOccurrences(of: urlString, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return String(cleaned.prefix(60))
    }

    private static func extractDirectCoordinates(from text: String) -> CLLocationCoordinate2D? {
        let pattern = #"^\s*(-?\d{1,2}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)\s*$"#
        return matchCoordinate(pattern: pattern, in: text)
    }

    private static func extractCoordinatesFromURLString(_ text: String) -> CLLocationCoordinate2D? {
        // Priority order: exact pin (!3d...!4d...), query params, then viewport center (@lat,lng)
        let patterns = [
            #"!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)"#,
            #"[?&](?:q|query|ll|destination)=(-?\d{1,2}\.\d+)(?:%2C|,|\+)+(-?\d{1,3}\.\d+)"#,
            #"@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)"#
        ]
        for pattern in patterns {
            if let coord = matchCoordinate(pattern: pattern, in: text) {
                return coord
            }
        }
        return nil
    }

    private static func extractPlaceName(from urlString: String) -> String? {
        let pattern = #"/maps/place/([^/@?]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: urlString, range: NSRange(urlString.startIndex..., in: urlString)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: urlString) else {
            return nil
        }
        let raw = String(urlString[range]).replacingOccurrences(of: "+", with: " ")
        return raw.removingPercentEncoding?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func matchCoordinate(pattern: String, in text: String) -> CLLocationCoordinate2D? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 3,
              let latRange = Range(match.range(at: 1), in: text),
              let lonRange = Range(match.range(at: 2), in: text),
              let lat = Double(text[latRange]),
              let lon = Double(text[lonRange]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}
