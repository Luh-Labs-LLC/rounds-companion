import Foundation

/// One distance the golfer hit a club: the distance they said, or the GPS
/// measurement when they didn't say one.
public struct ClubSample: Hashable, Sendable {
    public let club: Club
    public let yards: Int

    public init(club: Club, yards: Int) {
        self.club = club
        self.yards = yards
    }
}

/// The golfer's typical distance with a club, from their own logged shots.
public struct ClubDistance: Hashable, Sendable {
    public let club: Club
    public let typicalYards: Int
    public let shots: Int
}

/// Club suggestions by plain math: the median of the golfer's own logged
/// distances per club, and the club whose median is closest to a target.
/// No model, no benchmark data.
public enum ClubBook {
    public static func distances(from samples: [ClubSample]) -> [ClubDistance] {
        var byClub: [Club: [Int]] = [:]
        for sample in samples where sample.club != .putter && ShotRecord.plausibleYards.contains(sample.yards) {
            byClub[sample.club, default: []].append(sample.yards)
        }
        return byClub
            .map { club, yards in ClubDistance(club: club, typicalYards: median(yards), shots: yards.count) }
            .sorted { ($0.typicalYards, $0.club.shortName) > ($1.typicalYards, $1.club.shortName) }
    }

    /// The club whose typical distance is closest to `yards`; on a tie, the
    /// longer club, so the shot gets there.
    public static func suggest(forYards yards: Int, in book: [ClubDistance]) -> ClubDistance? {
        book.min { a, b in
            let da = abs(a.typicalYards - yards)
            let db = abs(b.typicalYards - yards)
            return da == db ? a.typicalYards > b.typicalYards : da < db
        }
    }

    /// Plain-text lines for the caddie's facts sheet.
    public static func describe(_ book: [ClubDistance]) -> String {
        guard !book.isEmpty else { return "Typical club distances: none logged yet" }
        let list = book.map { "\($0.club.shortName) \($0.typicalYards) y (\($0.shots) shot\($0.shots == 1 ? "" : "s"))" }
        return "Typical club distances from the golfer's logged shots: " + list.joined(separator: ", ")
    }

    static func median(_ values: [Int]) -> Int {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count % 2 == 1 { return sorted[middle] }
        return Int((Double(sorted[middle - 1] + sorted[middle]) / 2).rounded())
    }
}
