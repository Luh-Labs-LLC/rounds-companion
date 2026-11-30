import RoundsKit
import SwiftUI
import UIKit

/// Round statistics, all computed in code from the logged shots, plus the
/// cloud debrief once there is signal.
struct SummaryView: View {
    let round: Round

    @State private var isWriting = false
    @State private var debriefProblem: String?
    @State private var copiedWebLink = false
    @State private var connectivity = Connectivity()

    static let debriefInstructions = """
    You are a supportive golf coach writing a short debrief right after a round.
    Use ONLY the facts given. Write three short paragraphs: what went well, what cost the most strokes, \
    and one practice focus for next time. Refer to holes and clubs only as they appear in the facts.
    Do not use any number that is not in the facts. Do not mention strokes gained, handicaps or benchmarks.
    """

    var body: some View {
        let holes = round.holeScores()
        let stats = RoundStats(holes: holes)

        List {
            if !connectivity.isOnline {
                Section {
                    Label("No signal. The debrief will be written by the on-device model.", systemImage: "antenna.radiowaves.left.and.right.slash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(red: 61 / 255, green: 214 / 255, blue: 140 / 255))
                }
            }

            Section("Score") {
                LabeledContent("Holes played", value: "\(stats.holesPlayed)")
                LabeledContent("Strokes", value: "\(stats.strokes)")
                LabeledContent("To par", value: ScoreText.toPar(stats.scoreToPar))
                if stats.penaltyStrokes > 0 {
                    LabeledContent("Penalty strokes", value: "\(stats.penaltyStrokes)")
                }
            }

            Section("Tee to green") {
                LabeledContent("Fairways", value: stats.fairwayOpportunities == 0
                    ? "—" : "\(stats.fairwaysHit) of \(stats.fairwayOpportunities)")
                LabeledContent("Greens in regulation", value: stats.holesPlayed == 0
                    ? "—" : "\(stats.greensInRegulation) of \(stats.holesPlayed)")
                LabeledContent("Putts", value: "\(stats.putts)")
            }

            Section("Misses") {
                if stats.missesByDirection.isEmpty {
                    Text("No misses by direction recorded.").foregroundStyle(.secondary)
                } else {
                    ForEach(MissDirection.allCases, id: \.self) { direction in
                        if let count = stats.missesByDirection[direction] {
                            LabeledContent(direction.rawValue.capitalized, value: "\(count)")
                        }
                    }
                }
            }

            Section {
                let logged = round.shots
                let onDevice = logged.filter { $0.source == .onDevice }
                let cloud = logged.filter { $0.source == .cloud }
                let wordsOnly = logged.filter { $0.source == .notUsed }
                let offline = onDevice.count + wordsOnly.count
                HStack {
                    SourceBadge(source: .onDevice, compact: true)
                    Spacer()
                    Text("\(onDevice.count) shots\(Self.averageLatency(onDevice))")
                }
                HStack {
                    SourceBadge(source: .cloud, compact: true)
                    Spacer()
                    Text("\(cloud.count) shots\(Self.averageLatency(cloud))")
                }
                HStack {
                    SourceBadge(source: .notUsed, compact: true)
                    Spacer()
                    Text("\(wordsOnly.count) shots")
                }
                LabeledContent("Logged without needing signal",
                               value: logged.isEmpty ? "—" : "\(offline) of \(logged.count)")
            } header: {
                Text("Where the AI ran")
            } footer: {
                Text("From the Firebase AI Logic SDK's own report for each shot. On-device and words-only shots need no connection.")
            }

            Section {
                if let text = round.debriefText {
                    HStack {
                        Text("Debrief").font(.headline)
                        Spacer()
                        SourceBadge(source: AnswerSource(rawValue: round.debriefSourceRaw ?? "") ?? .unknown, compact: true)
                    }
                    Text(text)
                    if let ms = round.debriefLatencyMs, let model = round.debriefModelVersion {
                        Text("\(ms) ms · \(model)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                if let debriefProblem {
                    Text(debriefProblem).font(.footnote).foregroundStyle(.secondary)
                }
                Button {
                    Task { await writeDebrief(holes: holes) }
                } label: {
                    HStack {
                        Label(round.debriefText == nil ? "Write the debrief" : "Rewrite the debrief",
                              systemImage: "text.alignleft")
                        if isWriting {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(isWriting || stats.holesPlayed == 0)
            } header: {
                Text("Post-round debrief")
            } footer: {
                Text("Prefer cloud: the debrief covers the whole round, so it runs on Gemini when there is signal and falls back to the on-device model when there is not. Everything above is computed on this phone.")
            }

            Section {
                ShotMapView(round: round)
            } header: {
                Text("Shot map")
            } footer: {
                Text("Where each shot was hit from, from the phone's GPS (Apple Maps satellite imagery; no course data). The map needs signal to draw; positions are recorded offline.")
            }

            Section("By hole") {
                ForEach(holes.filter { !$0.shots.isEmpty }, id: \.number) { hole in
                    LabeledContent("Hole \(hole.number) · par \(hole.par)",
                                   value: "\(hole.strokes) (\(ScoreText.toPar(hole.strokes - hole.par)))")
                }
            }

            if stats.holesPlayed > 0, let reviewURL = webReviewURL(holes: holes) {
                Section {
                    ShareLink(item: reviewURL) {
                        Label("Share Rounds Review link", systemImage: "safari")
                    }
                    Button {
                        UIPasteboard.general.string = reviewURL.absoluteString
                        copiedWebLink = true
                    } label: {
                        Label(
                            copiedWebLink ? "Copied link for Chrome" : "Copy link for Chrome",
                            systemImage: copiedWebLink ? "checkmark" : "doc.on.doc"
                        )
                    }
                } header: {
                    Text("Rounds Review (Chrome)")
                } footer: {
                    Text("Opens this round in the Chrome web companion (Gemini Nano). The round is encoded in the link fragment and stays on your devices until you run a cloud call.")
                }
            }
        }
        .navigationTitle("Summary")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: shareText(holes: holes)) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }

    private func shareText(holes: [HoleScore]) -> String {
        var text = "Rounds by StatLab: \(round.courseName)\n\n" + CaddieFacts.roundFacts(for: holes)
        if let debrief = round.debriefText {
            text += "\n\nDebrief:\n" + debrief
        }
        return text
    }

    private func webReviewURL(holes: [HoleScore]) -> URL? {
        let encoded = Data(shareText(holes: holes).utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return URL(string: "https://statlab-rounds-companion.web.app/#r=\(encoded)")
    }

    private static func averageLatency(_ shots: [LoggedShot]) -> String {
        let values = shots.compactMap(\.latencyMs)
        guard !values.isEmpty else { return "" }
        return " · avg \(values.reduce(0, +) / values.count) ms"
    }

    private func writeDebrief(holes: [HoleScore]) async {
        isWriting = true
        debriefProblem = nil
        defer { isWriting = false }
        let facts = CaddieFacts.roundFacts(for: holes)
        do {
            let answer = try await HybridText.generate(
                prompt: facts,
                instructions: Self.debriefInstructions,
                mode: .preferCloud
            )
            guard CaddieFacts.answerUsesOnlyKnownNumbers(answer.text, facts: facts) else {
                debriefProblem = "The model's debrief used a number the app didn't compute, so it was discarded. Try again."
                return
            }
            round.debriefText = answer.text
            round.debriefModelVersion = answer.modelVersion
            round.debriefSourceRaw = answer.source.rawValue
            round.debriefLatencyMs = answer.latencyMilliseconds
        } catch {
            debriefProblem = "Neither Gemini nor the on-device model could write the debrief. (\(ErrorText.brief(error)))"
        }
    }
}
