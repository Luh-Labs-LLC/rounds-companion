import Foundation
import Observation

/// Diagnostics: one prefer-on-device call and one cloud-only call with a fixed
/// prompt, to check both paths on a device (the Wednesday kill check ran on this).
@MainActor
@Observable
final class HybridProbe {
    static let prompt = "In one sentence, give a golfer a tip for staying calm after a bad hole."

    private(set) var isRunning = false
    private(set) var result: AIResult?
    private(set) var errorMessage: String?

    var onDeviceStatus: String { HybridText.onDeviceStatus }

    func run() async {
        await perform { try await HybridText.preferOnDevice(prompt: Self.prompt) }
    }

    func runCloud() async {
        await perform { try await HybridText.cloudOnly(prompt: Self.prompt, instructions: nil) }
    }

    private func perform(_ call: () async throws -> AIResult) async {
        guard !isRunning else { return }
        isRunning = true
        errorMessage = nil
        defer { isRunning = false }

        do {
            result = try await call()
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
