import SwiftUI
import MapKit

struct RouteMapView: UIViewRepresentable {
    let userLocation: CLLocation?
    let destination: DestinationItem?
    let routes: [MKRoute]
    let selectedRouteIndex: Int
    let isNavigating: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.pointOfInterestFilter = .includingAll
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        let coordinator = context.coordinator

        // Initial center on user location
        if !coordinator.hasCenteredOnUser, let loc = userLocation, destination == nil {
            coordinator.hasCenteredOnUser = true
            let region = MKCoordinateRegion(
                center: loc.coordinate,
                latitudinalMeters: 1500,
                longitudinalMeters: 1500
            )
            mapView.setRegion(region, animated: true)
        }

        // Update destination pin if changed
        let destID = destination?.id
        if coordinator.lastDestinationID != destID {
            coordinator.lastDestinationID = destID
            mapView.removeAnnotations(mapView.annotations.filter { !($0 is MKUserLocation) })
            if let dest = destination {
                let pin = MKPointAnnotation()
                pin.title = dest.name
                pin.subtitle = dest.subtitle
                pin.coordinate = dest.coordinate
                mapView.addAnnotation(pin)
            }
        }

        // Update route polylines if changed
        let routeKey = "\(routes.count)-\(selectedRouteIndex)-\(routes.first?.distance ?? 0)"
        if coordinator.lastRouteKey != routeKey {
            coordinator.lastRouteKey = routeKey
            mapView.removeOverlays(mapView.overlays)

            var activePolyline: MKPolyline?
            for (idx, route) in routes.enumerated() {
                if idx == selectedRouteIndex {
                    activePolyline = route.polyline
                } else {
                    mapView.addOverlay(route.polyline, level: .aboveRoads)
                }
            }
            if let active = activePolyline {
                coordinator.activePolyline = active
                mapView.addOverlay(active, level: .aboveRoads)

                if !isNavigating {
                    let rect = active.boundingMapRect
                    mapView.setVisibleMapRect(
                        rect,
                        edgePadding: UIEdgeInsets(top: 160, left: 48, bottom: 260, right: 48),
                        animated: true
                    )
                }
            } else {
                coordinator.activePolyline = nil
            }
        }

        // Switch tracking mode during active navigation
        if coordinator.wasNavigating != isNavigating {
            coordinator.wasNavigating = isNavigating
            if isNavigating {
                mapView.setUserTrackingMode(.followWithHeading, animated: true)
            } else {
                mapView.setUserTrackingMode(.none, animated: true)
            }
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var hasCenteredOnUser = false
        var lastDestinationID: UUID?
        var lastRouteKey: String = ""
        var wasNavigating = false
        weak var activePolyline: MKPolyline?

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: polyline)
            if polyline === activePolyline {
                renderer.strokeColor = UIColor.systemBlue
                renderer.lineWidth = 6
            } else {
                renderer.strokeColor = UIColor.systemGray3
                renderer.lineWidth = 4
            }
            renderer.lineCap = .round
            renderer.lineJoin = .round
            return renderer
        }
    }
}
