import RoundsKit
import SwiftData
import SwiftUI

/// A round in progress: one hole at a time, its shots, the caddie, and the
/// entry bar for the next shot.
struct RoundView: View {
    @Environment(\.modelContext) private var context
    @Bindable var round: Round
    @Query private var allRounds: [Round]

    @State private var hole = 1
    @State private var entry = ""
    @State private var isLogging = false
    @State private var message: String?
    @State private var speech = SpeechInput()
    @State private var location = LocationTracker()
    @State private var connectivity = Connectivity()
    @FocusState private var entryFocused: Bool
    @State private var targetYards = ""
    @State private var lastSubmitted: (text: String, at: Date)?

    var body: some View {
        let holeShots = round.shotsOnHole(hole)
        let stats = RoundStats(holes: round.holeScores())
        let clubBook = ClubBook.distances(from: allRounds.flatMap { $0.clubSamples() })

        List {
            Section {
                HStack {
                    Button {
                        hole = max(1, hole - 1)
                    } label: {
                        Image(systemName: "chevron.left.circle.fill").font(.title2)
                    }
                    .buttonStyle(.borderless)
                    .disabled(hole == 1)

                    Spacer()
                    VStack(spacing: 2) {
                        Text("Hole \(hole)")
                            .font(.system(size: 30, weight: .heavy))
                            .fontWidth(.condensed)
                        Text("Par \(round.par(ofHole: hole))"
                             + (round.yards(ofHole: hole).map { " · \($0) y" } ?? "")
                             + " · \(holeShots.count) logged")
                            .font(.subheadline.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    Button {
                        hole = min(round.holeCount, hole + 1)
                    } label: {
                        Image(systemName: "chevron.right.circle.fill").font(.title2)
                    }
                    .buttonStyle(.borderless)
                    .disabled(hole == round.holeCount)
                }
                if !connectivity.isOnline {
                    Label("No signal. Shots, voice and the caddie keep running on this iPhone.", systemImage: "antenna.radiowaves.left.and.right.slash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(red: 61 / 255, green: 214 / 255, blue: 140 / 255))
                }
                if let teeName = round.teeName {
                    LabeledContent("Tees", value: teeName)
                }
                LabeledContent("GPS", value: location.statusText)
                LabeledContent("Round", value: stats.holesPlayed == 0
                    ? "No shots yet"
                    : "\(stats.strokes) strokes thru \(stats.holesPlayed), \(ScoreText.toPar(stats.scoreToPar))")
            }

            Section("Shots") {
                if holeShots.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No shots on this hole yet. Tap the mic and say the shot, or tap an example:")
                            .foregroundStyle(.secondary)
                        ForEach(Self.examples, id: \.self) { example in
                            Button {
                                entry = example
                            } label: {
                                Text(example)
                                    .font(.footnote)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    ForEach(Array(holeShots.enumerated()), id: \.element.id) { index, shot in
                        ShotRow(
                            number: index + 1,
                            shot: shot,
                            measured: index + 1 < holeShots.count
                                ? ShotMeasure.measure(from: shot.fix, to: holeShots[index + 1].fix)
                                : nil
                        )
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            let shot = holeShots[index]
                            round.shots.removeAll { $0.id == shot.id }
                            context.delete(shot)
                        }
                        try? context.save()
                    }
                }
            }

            Section {
                CaddieCard(holes: round.holeScores(), clubFacts: ClubBook.describe(clubBook))
            }

            Section {
                HStack {
                    TextField("Yards to the target", text: $targetYards)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 170)
                    Spacer()
                    if let yards = Int(targetYards), let pick = ClubBook.suggest(forYards: yards, in: clubBook) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(pick.club.shortName).font(.title3.bold())
                            Text("your typical \(pick.typicalYards) y, \(pick.shots) shot\(pick.shots == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if clubBook.isEmpty {
                    Text("Log shots with distances (or let GPS measure them) and your clubs appear here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text(clubBook.map { "\($0.club.shortName) \($0.typicalYards)" }.joined(separator: " · "))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Club for a distance")
            } footer: {
                Text("Plain math: the median of your own logged distances per club, across your rounds. No AI, no benchmarks.")
            }

            Section {
                NavigationLink {
                    SummaryView(round: round)
                } label: {
                    Label("Round summary", systemImage: "chart.bar.fill")
                }
            }
        }
        .navigationTitle(round.courseName)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            entryBar
        }
        .onAppear { location.start() }
        .onDisappear { location.stop() }
    }

    private var entryBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if speech.isListening {
                Label("Listening on this iPhone… tap the mic again when you're done.", systemImage: "waveform")
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else if case let .unavailable(problem) = speech.state {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                TextField(speech.isListening ? "Say the shot…" : "7i 162 right bunker", text: $entry)
                    .textFieldStyle(.plain)
                    .submitLabel(.send)
                    .focused($entryFocused)
                    .onSubmit(logShot)
                    .disabled(isLogging)

                if !speech.isListening, !entry.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: logShot) {
                        if isLogging {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.up.circle.fill").font(.title)
                        }
                    }
                    .disabled(isLogging)
                    .accessibilityLabel("Log this shot")
                }

                Button {
                    toggleListening()
                } label: {
                    Image(systemName: speech.isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.black)
                        .frame(width: 44, height: 44)
                        .background(speech.isListening ? Color.red : Color.accentColor, in: Circle())
                }
                .disabled(isLogging)
                .accessibilityLabel(speech.isListening ? "Stop listening and log the shot" : "Speak a shot")
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255), in: Capsule())
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color.black)
        .onChange(of: speech.transcript) { _, words in
            if speech.isListening { entry = words }
        }
    }

    private func toggleListening() {
        if speech.isListening {
            speech.stop()
            return
        }
        speech.clearProblem()
        message = nil
        entry = ""
        Task {
            await speech.start { words in
                entry = words
                submit(words)
            }
        }
    }

    private func logShot() {
        if speech.isListening {
            // Stopping hands the transcript to submit() once; don't send it twice.
            speech.stop()
            return
        }
        submit(entry)
    }

    private func submit(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isLogging else { return }
        if let last = lastSubmitted, last.text == text, Date().timeIntervalSince(last.at) < 5 {
            return
        }
        lastSubmitted = (text, Date())
        isLogging = true
        message = nil
        let holeNumber = hole
        // Where the golfer is standing now is where this shot was hit from.
        let fix = location.usableFix

        Task {
            let outcome = await ShotLogger.structure(text)
            isLogging = false
            guard let record = outcome.record else {
                message = "Couldn't find a club in “\(text)”. Try something like “7i 150 right”."
                return
            }
            let shot = LoggedShot(holeNumber: holeNumber, rawText: text, record: record, ai: outcome.ai, fix: fix)
            // Append through the round's relationship (so the hole list updates at
            // once) and save immediately, rather than relying on the inverse.
            context.insert(shot)
            round.shots.append(shot)
            try? context.save()
            entry = ""
            if outcome.ai == nil {
                message = "Saved from your words only; the model didn't answer."
                    + (outcome.aiError.map { " (\(String($0.prefix(220))))" } ?? "")
            }
            // Holed out: show the hole's score and move to the next hole.
            if record.outcome == .holed {
                let strokes = round.holeScores().first { $0.number == holeNumber }?.strokes ?? 0
                let par = round.par(ofHole: holeNumber)
                var note = "Hole \(holeNumber): \(strokes) (\(ScoreText.toPar(strokes - par)))."
                if holeNumber < round.holeCount, hole == holeNumber {
                    hole = holeNumber + 1
                    note += " On to hole \(holeNumber + 1)."
                } else if holeNumber == round.holeCount {
                    note += " Round complete: open the summary for the debrief."
                }
                message = note
            }
        }
    }

    static let examples = [
        "driver 250 fairway",
        "7 iron, pushed it right into the bunker",
        "pw 95 green",
        "putter, holed it",
    ]
}

struct ShotRow: View {
    let number: Int
    let shot: LoggedShot
    var measured: ShotMeasure.Measurement?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(number).").foregroundStyle(.secondary)
                Text(shot.record?.summary ?? "Unreadable shot").font(.body.weight(.semibold))
                Spacer()
                SourceBadge(source: shot.source, compact: true)
            }
            HStack(spacing: 6) {
                Text("“\(shot.rawText)”")
                if let ms = shot.latencyMs {
                    Text("· \(ms) ms")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            if let measured {
                Label("GPS measured \(measured.yards) y (±\(measured.uncertaintyYards))", systemImage: "location.fill")
                    .font(.footnote)
                    .foregroundStyle(.teal)
            }
        }
        .padding(.vertical, 2)
    }
}
