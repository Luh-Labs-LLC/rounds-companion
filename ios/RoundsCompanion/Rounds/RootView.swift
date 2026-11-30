import RoundsKit
import SwiftData
import SwiftUI

/// Home: start a round, reopen past rounds, and the diagnostics screen.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Round.startedAt, order: .reverse) private var rounds: [Round]
    @State private var path: [Round] = []
    @State private var showingNewRound = false
    @State private var roundToOpen: Round?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    Button {
                        showingNewRound = true
                    } label: {
                        Label("Start a round", systemImage: "flag.fill")
                            .font(.headline)
                    }
                } footer: {
                    Text("Log shots by typing shorthand like “7i 162 right bunker” or plain words. Everything stays on this phone and works without signal.")
                }

                if rounds.isEmpty {
                    Section("How Rounds works") {
                        HowItWorksRow(
                            symbol: "iphone",
                            tint: .green,
                            title: "On your phone, no signal needed",
                            detail: "Voice logging, shot structuring, the caddie and GPS distances run on this iPhone with Apple's on-device model."
                        )
                        HowItWorksRow(
                            symbol: "cloud",
                            tint: .blue,
                            title: "In the cloud when it helps",
                            detail: "Reading a scorecard photo goes to Gemini through Firebase AI Logic. The post-round debrief prefers Gemini and falls back to the phone without signal."
                        )
                        HowItWorksRow(
                            symbol: "checkmark.seal",
                            tint: .orange,
                            title: "Your numbers, never the model's",
                            detail: "Stats are computed in code. Every AI result shows where it ran."
                        )
                    }
                }

                if !rounds.isEmpty {
                    Section("Rounds") {
                        ForEach(rounds) { round in
                            NavigationLink(value: round) {
                                RoundRow(round: round)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(rounds[index]) }
                        }
                    }
                }

                Section {
                    NavigationLink {
                        ProbeView()
                    } label: {
                        Label("Diagnostics", systemImage: "stethoscope")
                    }
                } footer: {
                    Text("On-device model: \(HybridText.onDeviceStatus)")
                }
            }
            .navigationTitle("Rounds")
            .navigationDestination(for: Round.self) { round in
                RoundView(round: round)
            }
            .sheet(isPresented: $showingNewRound, onDismiss: {
                // Push only after the sheet has gone; pushing while it closes can
                // be dropped, which left the golfer on the home screen.
                if let round = roundToOpen {
                    roundToOpen = nil
                    path.append(round)
                }
            }) {
                NewRoundView { round in
                    context.insert(round)
                    try? context.save()
                    roundToOpen = round
                }
            }
        }
    }
}

struct RoundRow: View {
    let round: Round

    var body: some View {
        let stats = RoundStats(holes: round.holeScores())
        VStack(alignment: .leading, spacing: 2) {
            Text(round.courseName).font(.headline)
            HStack(spacing: 6) {
                Text(round.startedAt, style: .date)
                Text("·")
                Text(stats.holesPlayed == 0 ? "No shots yet" : "Thru \(stats.holesPlayed), \(ScoreText.toPar(stats.scoreToPar))")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

struct HowItWorksRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

enum ScoreText {
    static func toPar(_ value: Int) -> String {
        value == 0 ? "E" : value > 0 ? "+\(value)" : "\(value)"
    }
}
