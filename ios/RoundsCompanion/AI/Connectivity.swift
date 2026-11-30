import Foundation
import Network
import Observation

/// Whether the phone has a network path right now, so screens can say what
/// will run where (no signal: shots, voice and the caddie still run on the
/// phone; the debrief falls back to the on-device model).
@MainActor
@Observable
final class Connectivity {
    private(set) var isOnline = true

    @ObservationIgnored private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = Self.makeHandler { [weak self] online in
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "rounds.connectivity"))
    }

    // The path handler runs on the monitor's queue, so it is created outside
    // the main actor.
    nonisolated private static func makeHandler(
        _ update: @escaping @Sendable (Bool) -> Void
    ) -> @Sendable (NWPath) -> Void {
        { path in update(path.status == .satisfied) }
    }
}
