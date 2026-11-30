import CoreLocation
import MapKit
import RoundsKit
import SwiftUI

/// Satellite map of where each shot was hit from, drawn from the GPS
/// positions the app recorded with each shot. Apple MapKit: no API key and no
/// course data. The imagery needs signal; the positions were recorded offline.
/// APIs checked against Apple's documentation (MapKit for SwiftUI, iOS 17).
struct ShotMapView: View {
    let round: Round

    struct Pin: Identifiable {
        let id: UUID
        let number: Int
        let title: String
        let coordinate: CLLocationCoordinate2D
    }

    struct HoleGroup: Identifiable {
        let id: Int
        let pins: [Pin]
    }

    private var groups: [HoleGroup] {
        (1...max(round.holeCount, 1)).compactMap { hole in
            let pins = round.shotsOnHole(hole).enumerated().compactMap { index, shot -> Pin? in
                guard let fix = shot.fix else { return nil }
                return Pin(
                    id: shot.id,
                    number: index + 1,
                    title: "Hole \(hole) · " + (shot.record?.summary ?? "shot \(index + 1)"),
                    coordinate: CLLocationCoordinate2D(latitude: fix.latitude, longitude: fix.longitude)
                )
            }
            return pins.isEmpty ? nil : HoleGroup(id: hole, pins: pins)
        }
    }

    var body: some View {
        let holes = groups
        if holes.isEmpty {
            Text("No GPS positions yet. Allow location and log shots during a round, and each shot appears here where you hit it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            Map(initialPosition: .automatic) {
                ForEach(holes) { group in
                    MapPolyline(coordinates: group.pins.map(\.coordinate))
                        .stroke(Color.accentColor, lineWidth: 3)
                    ForEach(group.pins) { pin in
                        Marker(pin.title, monogram: Text("\(pin.number)"), coordinate: pin.coordinate)
                            .tint(Color.accentColor)
                    }
                }
            }
            .mapStyle(.imagery(elevation: .realistic))
            .frame(height: 320)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
