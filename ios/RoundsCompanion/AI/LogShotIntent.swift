import AppIntents
import Foundation
import RoundsKit
import SwiftData

/// "Hey Siri, log a shot in Rounds." Siri asks what the shot was, and the
/// answer goes through the same path as the in-app mic: the deterministic
/// parser plus the prefer-on-device Firebase AI Logic session, merged so the
/// golfer's words win. The shot is saved to the latest round on the hole in
/// play, and Siri reads back what was logged and where the AI ran.
/// APIs checked against Apple's documentation (App Intents).
struct LogShotIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a shot"
    static let description = IntentDescription("Log a golf shot in your current round, hands-free.")
    static let openAppWhenRun = false

    @Parameter(title: "Shot", requestValueDialog: IntentDialog("What was the shot?"))
    var shot: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: Round.self, LoggedShot.self, Course.self)
        let context = container.mainContext
        var latest = FetchDescriptor<Round>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        latest.fetchLimit = 1
        guard let round = try context.fetch(latest).first else {
            return .result(dialog: IntentDialog("Start a round in Rounds first, then I can log shots."))
        }

        let hole = Self.holeInPlay(round)
        let outcome = await ShotLogger.structure(shot)
        guard let record = outcome.record else {
            return .result(dialog: IntentDialog("I couldn't find a club in that. Try something like seven iron, one fifty, right."))
        }
        let logged = LoggedShot(holeNumber: hole, rawText: shot, record: record, ai: outcome.ai)
        context.insert(logged)
        round.shots.append(logged)
        try context.save()

        let source = outcome.ai?.source.label.lowercased() ?? "from your words only"
        return .result(dialog: IntentDialog("Logged \(record.summary) on hole \(hole), \(source)."))
    }

    /// The hole of the most recent shot, or the next hole if that shot was holed.
    @MainActor
    static func holeInPlay(_ round: Round) -> Int {
        guard let last = round.shots.max(by: { $0.createdAt < $1.createdAt }) else { return 1 }
        if last.record?.outcome == .holed, last.holeNumber < round.holeCount {
            return last.holeNumber + 1
        }
        return last.holeNumber
    }
}

struct RoundsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogShotIntent(),
            phrases: [
                "Log a shot in \(.applicationName)",
                "Log my shot in \(.applicationName)",
            ],
            shortTitle: "Log a shot",
            systemImageName: "figure.golf"
        )
    }
}
