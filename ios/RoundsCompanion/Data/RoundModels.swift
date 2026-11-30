import Foundation
import RoundsKit
import SwiftData

/// A round in progress or finished. Stored on the device only.
@Model
final class Round {
    var id: UUID = UUID()
    var courseName: String = ""
    var startedAt: Date = Date()
    var finishedAt: Date?
    var pars: [Int] = []
    /// The tees played and each hole's yardage from them (0 = unknown).
    var teeName: String?
    var holeYards: [Int] = []

    /// The cloud debrief, kept once written.
    var debriefText: String?
    var debriefModelVersion: String?
    var debriefSourceRaw: String?
    var debriefLatencyMs: Int?

    @Relationship(deleteRule: .cascade, inverse: \LoggedShot.round)
    var shots: [LoggedShot] = []

    init(courseName: String, pars: [Int]) {
        self.courseName = courseName
        self.pars = pars
        self.startedAt = Date()
    }

    var holeCount: Int { pars.count }

    func par(ofHole number: Int) -> Int {
        pars.indices.contains(number - 1) ? pars[number - 1] : 4
    }

    /// The hole's yardage from the tees played, if known.
    func yards(ofHole number: Int) -> Int? {
        guard holeYards.indices.contains(number - 1), holeYards[number - 1] > 0 else { return nil }
        return holeYards[number - 1]
    }

    func shotsOnHole(_ number: Int) -> [LoggedShot] {
        shots.filter { $0.holeNumber == number }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Distances for club suggestions: what the golfer said for each shot, or
    /// the GPS measurement to the next shot when they didn't say one.
    func clubSamples() -> [ClubSample] {
        var samples: [ClubSample] = []
        for number in pars.indices.map({ $0 + 1 }) {
            let holeShots = shotsOnHole(number)
            for (index, shot) in holeShots.enumerated() {
                guard let record = shot.record else { continue }
                let measured = index + 1 < holeShots.count
                    ? ShotMeasure.measure(from: shot.fix, to: holeShots[index + 1].fix)?.yards
                    : nil
                if let yards = record.distanceYards ?? measured {
                    samples.append(ClubSample(club: record.club, yards: yards))
                }
            }
        }
        return samples
    }

    /// The round as RoundsKit sees it, for stats computed in code.
    func holeScores() -> [HoleScore] {
        pars.indices.map { index in
            let number = index + 1
            return HoleScore(number: number, par: pars[index], shots: shotsOnHole(number).compactMap(\.record))
        }
    }
}

/// One logged shot: the golfer's words, the resulting record, and which model
/// (if any) helped structure it.
@Model
final class LoggedShot {
    var id: UUID = UUID()
    var holeNumber: Int = 1
    var createdAt: Date = Date()
    var rawText: String = ""
    /// `ShotRecord` encoded as JSON, so SwiftData never has to store an enum
    /// with associated values.
    var recordData: Data = Data()
    var sourceRaw: String = AnswerSource.notUsed.rawValue
    var modelVersion: String?
    var latencyMs: Int?
    /// Where the shot was hit from (the phone's position when it was logged).
    var latitude: Double?
    var longitude: Double?
    var accuracyMeters: Double?
    var round: Round?

    init(holeNumber: Int, rawText: String, record: ShotRecord, ai: AIResult?, fix: GeoFix? = nil) {
        self.holeNumber = holeNumber
        self.rawText = rawText
        self.createdAt = Date()
        self.recordData = (try? JSONEncoder().encode(record)) ?? Data()
        self.sourceRaw = (ai?.source ?? .notUsed).rawValue
        self.modelVersion = ai?.modelVersion
        self.latencyMs = ai?.latencyMilliseconds
        self.latitude = fix?.latitude
        self.longitude = fix?.longitude
        self.accuracyMeters = fix?.accuracyMeters
    }

    var fix: GeoFix? {
        guard let latitude, let longitude, let accuracyMeters else { return nil }
        return GeoFix(latitude: latitude, longitude: longitude, accuracyMeters: accuracyMeters)
    }

    var record: ShotRecord? { try? JSONDecoder().decode(ShotRecord.self, from: recordData) }

    var source: AnswerSource { AnswerSource(rawValue: sourceRaw) ?? .unknown }
}

/// A course saved for later rounds: its pars and every set of tees read from
/// the scorecard (or entered by hand). Stored on the device only.
@Model
final class Course {
    var id: UUID = UUID()
    var name: String = ""
    var pars: [Int] = []
    /// `[TeeSet]` encoded as JSON.
    var teesData: Data = Data()
    var updatedAt: Date = Date()

    init(name: String, pars: [Int], tees: [TeeSet]) {
        self.name = name
        self.pars = pars
        self.teesData = (try? JSONEncoder().encode(tees)) ?? Data()
        self.updatedAt = Date()
    }

    var tees: [TeeSet] {
        get { (try? JSONDecoder().decode([TeeSet].self, from: teesData)) ?? [] }
        set { teesData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }
}
