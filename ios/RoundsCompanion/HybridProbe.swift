import Foundation
import Observation

/// Diagnostics: the same fixed prompt in each of the four Firebase AI Logic
/// inference modes, to check every path on a device (the Wednesday kill check
/// ran on the prefer-on-device call).
@MainActor
@Observable
final class HybridProbe {
    static let prompt = "In one sentence, give a golfer a tip for staying calm after a bad hole."

    private(set) var isRunning = false
    private(set) var result: AIResult?
    private(set) var errorMessage: String?
    private(set) var lastMode: InferenceMode?

    var onDeviceStatus: String { HybridText.onDeviceStatus }

    func run(_ mode: InferenceMode = .preferOnDevice) async {
        guard !isRunning else { return }
        isRunning = true
        errorMessage = nil
        lastMode = mode
        defer { isRunning = false }

        do {
            result = try await HybridText.generate(prompt: Self.prompt, mode: mode)
        } catch {
            result = nil
            errorMessage = String(describing: error)
        }
    }
}

/// A short, readable form of an error for small captions in the UI.
enum ErrorText {
    static func brief(_ error: any Error) -> String {
        let text = String(describing: error)
        return text.count > 220 ? String(text.prefix(220)) + "…" : text
    }
}
