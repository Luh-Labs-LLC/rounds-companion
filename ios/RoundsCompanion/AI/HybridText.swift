import FirebaseAILogic
import Foundation
import UIKit

/// Where an answer came from, read from the SDK's own report
/// (`GenerateContentResponse.modelVersion`), never inferred. `.notUsed` marks a
/// result that came from deterministic code because no model answered.
enum AnswerSource: String, Equatable, Sendable {
    case onDevice
    case cloud
    case unknown
    case notUsed

    var label: String {
        switch self {
        case .onDevice: "On-device"
        case .cloud: "Cloud"
        case .unknown: "Unknown"
        case .notUsed: "Words only"
        }
    }
}

/// The four Firebase AI Logic inference modes, each built from the SDK's own
/// types (firebase-ios-sdk 12.19.3; see the hybrid configuration-options docs).
enum InferenceMode: String, CaseIterable, Sendable {
    /// `HybridModel(primary: system, secondary: gemini)`: on-device unless it is
    /// unavailable or cannot handle the request (for example an image).
    case preferOnDevice
    /// `HybridModel(primary: gemini, secondary: system)`: cloud unless offline.
    case preferCloud
    /// The system model alone: throws if Apple Intelligence is unavailable.
    case onlyOnDevice
    /// Gemini alone: throws without signal.
    case onlyCloud

    var label: String {
        switch self {
        case .preferOnDevice: "Prefer on-device"
        case .preferCloud: "Prefer cloud"
        case .onlyOnDevice: "Only on-device"
        case .onlyCloud: "Only cloud"
        }
    }
}

enum AIConfig {
    /// Cloud model (Gemini Developer API, no billing required).
    /// Checked against https://firebase.google.com/docs/ai-logic/models on 2026-11-23.
    static let cloudModelName = "gemini-3.5-flash-lite"

    /// The SDK's placeholder when a response carries no model version. Source:
    /// firebase-ios-sdk 12.19.3, FirebaseAI/Sources/GenerateContentResponse.swift
    static let unknownModelVersion = "unknown-model-version"
}

/// One model answer plus the SDK's report of who produced it.
struct AIResult: Sendable {
    let text: String
    let modelVersion: String
    let source: AnswerSource
    let latency: Duration
    let mode: InferenceMode
    /// Total tokens from the SDK's `usageMetadata`, when the answering model reports it.
    let totalTokens: Int?

    var latencyMilliseconds: Int {
        Int(Double(latency.components.seconds) * 1000 + Double(latency.components.attoseconds) / 1e15)
    }

    /// "1234 ms · model · 210 tokens · Prefer cloud"
    var detail: String {
        var parts = ["\(latencyMilliseconds) ms", modelVersion]
        if let totalTokens { parts.append("\(totalTokens) tokens") }
        parts.append(mode.label)
        return parts.joined(separator: " · ")
    }
}

/// Firebase AI Logic calls. Every call uses a fresh session: a session answers
/// one request at a time, and the SDK only falls back between models while the
/// first session has no history.
enum HybridText {
    nonisolated static func generate(
        prompt: String,
        instructions: String? = nil,
        mode: InferenceMode
    ) async throws -> AIResult {
        let (session, systemModelName) = makeSession(mode: mode, instructions: instructions)
        let clock = ContinuousClock()
        let start = clock.now
        let response = try await session.respond(to: prompt)
        return result(response, latency: clock.now - start, systemModelName: systemModelName, mode: mode)
    }

    /// Streams the answer: `onPartial` receives the text so far (snapshots are
    /// cumulative in both the on-device and the Gemini session; see
    /// GenerativeModelSession.streamResponse and GeminiModelSession in
    /// firebase-ios-sdk 12.19.3). Returns the finished answer with the SDK's report.
    nonisolated static func stream(
        prompt: String,
        instructions: String? = nil,
        mode: InferenceMode,
        onPartial: @escaping @MainActor @Sendable (String) -> Void
    ) async throws -> AIResult {
        let (session, systemModelName) = makeSession(mode: mode, instructions: instructions)
        let clock = ContinuousClock()
        let start = clock.now
        var text = ""
        var modelVersion = ""
        var tokens: Int?
        for try await snapshot in session.streamResponse(to: prompt) {
            text = snapshot.content
            modelVersion = snapshot.rawResponse.modelVersion
            tokens = snapshot.rawResponse.usageMetadata?.totalTokenCount ?? tokens
            let partial = text
            await onPartial(partial)
        }
        return AIResult(
            text: text,
            modelVersion: modelVersion,
            source: classify(modelVersion, systemModelName: systemModelName),
            latency: clock.now - start,
            mode: mode,
            totalTokens: (tokens ?? 0) > 0 ? tokens : nil
        )
    }

    nonisolated private static func classify(_ modelVersion: String, systemModelName: String) -> AnswerSource {
        if modelVersion == systemModelName { return .onDevice }
        if modelVersion.isEmpty || modelVersion == AIConfig.unknownModelVersion { return .unknown }
        return .cloud
    }

    /// Prefer the on-device model; fall back to Gemini in the cloud.
    nonisolated static func preferOnDevice(prompt: String, instructions: String? = nil) async throws -> AIResult {
        try await generate(prompt: prompt, instructions: instructions, mode: .preferOnDevice)
    }

    /// Same hybrid session with a photo. Apple's on-device model accepts text
    /// only, so the SDK's on-device session throws `unsupportedPromptContent`
    /// and the hybrid session retries on Gemini: routing by capability.
    /// (firebase-ios-sdk 12.19.3: Types/Public/Part.swift, HybridModelSession.swift)
    nonisolated static func preferOnDevice(image: UIImage, prompt: String) async throws -> AIResult {
        let (session, systemModelName) = makeSession(mode: .preferOnDevice, instructions: nil)
        let clock = ContinuousClock()
        let start = clock.now
        let response = try await session.respond(to: image, prompt)
        return result(response, latency: clock.now - start, systemModelName: systemModelName, mode: .preferOnDevice)
    }

    /// Cloud only (Gemini).
    nonisolated static func cloudOnly(prompt: String, instructions: String?) async throws -> AIResult {
        try await generate(prompt: prompt, instructions: instructions, mode: .onlyCloud)
    }

    nonisolated private static func makeSession(
        mode: InferenceMode,
        instructions: String?
    ) -> (GenerativeModelSession, String) {
        let ai = FirebaseAI.firebaseAI(backend: .googleAI())
        let systemModel = FirebaseAI.SystemLanguageModel.default
        let cloudModel = ai.geminiModel(name: AIConfig.cloudModelName)
        let session: GenerativeModelSession
        switch mode {
        case .preferOnDevice:
            session = ai.generativeModelSession(
                model: HybridModel(primary: systemModel, secondary: cloudModel),
                instructions: instructions
            )
        case .preferCloud:
            session = ai.generativeModelSession(
                model: HybridModel(primary: cloudModel, secondary: systemModel),
                instructions: instructions
            )
        case .onlyOnDevice:
            session = ai.generativeModelSession(model: systemModel, instructions: instructions)
        case .onlyCloud:
            session = ai.generativeModelSession(model: cloudModel, instructions: instructions)
        }
        return (session, systemModel._modelName)
    }

    /// The SDK sets modelVersion to the answering model's name. Comparing to the
    /// system model's `_modelName` mirrors the SDK's own hybrid integration test
    /// (FirebaseAI/Tests/TestApp/Tests/Integration/GenerativeModelSessionHybridTests.swift).
    nonisolated private static func result(
        _ response: GenerativeModelSession.Response<String>,
        latency: Duration,
        systemModelName: String,
        mode: InferenceMode
    ) -> AIResult {
        let modelVersion = response.rawResponse.modelVersion
        let source: AnswerSource
        if modelVersion == systemModelName {
            source = .onDevice
        } else if modelVersion.isEmpty || modelVersion == AIConfig.unknownModelVersion {
            source = .unknown
        } else {
            source = .cloud
        }
        let tokens = response.rawResponse.usageMetadata?.totalTokenCount
        return AIResult(
            text: response.content,
            modelVersion: modelVersion,
            source: source,
            latency: latency,
            mode: mode,
            totalTokens: (tokens ?? 0) > 0 ? tokens : nil
        )
    }

    /// Whether Apple's on-device model can answer right now, in words.
    @MainActor
    static var onDeviceStatus: String {
        switch FirebaseAI.SystemLanguageModel.default.availability {
        case .available:
            return "Available"
        case let .unavailable(reason):
            switch reason {
            case .deviceNotEligible:
                return "Unavailable: device not eligible"
            case .appleIntelligenceNotEnabled:
                return "Unavailable: Apple Intelligence is off"
            case .modelNotReady:
                return "Unavailable: model not ready (still downloading?)"
            case .unknown:
                return "Unavailable: unknown reason"
            @unknown default:
                return "Unavailable: \(String(describing: reason))"
            }
        }
    }
}
