import RoundsKit
import SwiftUI

/// The in-round caddie. Stats and club distances are computed in code
/// (`CaddieFacts`, `ClubBook`); the model, on-device first, only puts them into
/// words: a read on today's pattern, or an answer to the golfer's question.
/// An answer that contains a number not in the facts (or the question) is
/// discarded and the facts are shown instead.
struct CaddieCard: View {
    let holes: [HoleScore]
    let clubFacts: String

    @State private var result: AIResult?
    @State private var shownFacts: String?
    @State private var note: String?
    @State private var isRunning = false
    @State private var question = ""
    @State private var answeredQuestion: String?
    @State private var streaming: String?

    static let readInstructions = """
    You are a calm, encouraging golf caddie talking to the golfer during the round.
    Using ONLY the facts given, write exactly two short sentences: the clearest pattern so far, \
    then one simple adjustment for the next holes.
    Do not use any number that is not in the facts. Do not mention strokes gained or handicaps.
    """

    static let askInstructions = """
    You are a calm golf caddie answering the golfer's question during the round.
    Answer in one or two short sentences using ONLY the facts given. For club choice, use the \
    typical club distances listed. If the facts cannot answer the question, say so briefly.
    Do not use any number that is not in the facts or in the question.
    """

    private var hasShots: Bool { holes.contains { !$0.shots.isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Caddie", systemImage: "figure.golf").font(.headline)
                Spacer()
                if let result {
                    SourceBadge(source: result.source, compact: true)
                }
            }

            if let answeredQuestion {
                Text("“\(answeredQuestion)”")
                    .font(.footnote.italic())
                    .foregroundStyle(.secondary)
            }

            if let streaming {
                Text(streaming)
                    .foregroundStyle(.secondary)
                Label("Writing on this iPhone… numbers are checked when it finishes", systemImage: "text.cursor")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if let result {
                Text(result.text)
                Text(result.detail)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            } else if let shownFacts {
                Text(shownFacts).font(.footnote.monospaced())
            } else {
                Text(hasShots
                    ? "Ask for a read on today's pattern, or ask a question. It works offline."
                    : "Log a few shots, then ask for a read. You can also ask a question.")
                    .foregroundStyle(.secondary)
            }

            if let note {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                TextField("Ask your caddie… e.g. “what club from 150?”", text: $question)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.send)
                    .onSubmit { ask() }
                    .disabled(isRunning)
                Button("Ask") { ask() }
                    .buttonStyle(.bordered)
                    .disabled(isRunning || question.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Button {
                Task { await run(question: nil) }
            } label: {
                if isRunning {
                    ProgressView()
                } else {
                    Text(result == nil || answeredQuestion != nil ? "Get a read" : "Refresh the read")
                }
            }
            .buttonStyle(.bordered)
            .disabled(isRunning || !hasShots)
        }
        .padding(.vertical, 4)
    }

    private func ask() {
        let text = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isRunning else { return }
        Task { await run(question: text) }
    }

    private func run(question asked: String?) async {
        isRunning = true
        defer { isRunning = false }
        note = nil
        let facts = CaddieFacts.facts(for: holes) + "\n" + clubFacts
        let prompt = asked.map { facts + "\n\nThe golfer asks: " + $0 } ?? facts
        let allowedNumbers = facts + "\n" + (asked ?? "")
        do {
            result = nil
            shownFacts = nil
            streaming = ""
            let answer = try await HybridText.stream(
                prompt: prompt,
                instructions: asked == nil ? Self.readInstructions : Self.askInstructions,
                mode: .preferOnDevice
            ) { partial in
                streaming = partial
            }
            streaming = nil
            answeredQuestion = asked
            if CaddieFacts.answerUsesOnlyKnownNumbers(answer.text, facts: allowedNumbers) {
                result = answer
                shownFacts = nil
                if asked != nil { question = "" }
            } else {
                result = nil
                shownFacts = facts
                note = "The model used a number the app didn't compute, so here are the facts instead."
            }
        } catch {
            streaming = nil
            result = nil
            answeredQuestion = asked
            shownFacts = facts
            note = "The model didn't answer, so here are the computed facts. (\(ErrorText.brief(error)))"
        }
    }
}
