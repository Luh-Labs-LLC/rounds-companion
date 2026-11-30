import SwiftUI

/// Diagnostics screen: on-device availability and one hybrid call.
struct ProbeView: View {
    @State private var probe = HybridProbe()

    var body: some View {
        List {
            Section("On-device model") {
                LabeledContent("Status", value: probe.onDeviceStatus)
            }

            Section {
                ForEach(InferenceMode.allCases, id: \.self) { mode in
                    Button {
                        Task { await probe.run(mode) }
                    } label: {
                        HStack {
                            Text(mode == .preferOnDevice ? "Run hybrid call (\(mode.label))" : "Run \(mode.label)")
                            if probe.isRunning, probe.lastMode == mode {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(probe.isRunning)
                }
            } header: {
                Text("Firebase AI Logic inference modes")
            } footer: {
                Text("Prompt: \(HybridProbe.prompt) Try each mode in Airplane Mode too: prefer-cloud falls back to the on-device model, only-cloud fails.")
            }

            if let result = probe.result {
                Section("Answer") {
                    Text(result.text)
                }
                Section("Routing (reported by the SDK)") {
                    HStack {
                        Text("Answered by")
                        Spacer()
                        SourceBadge(source: result.source)
                    }
                    LabeledContent("modelVersion", value: result.modelVersion)
                        .textSelection(.enabled)
                    LabeledContent("Latency", value: "\(result.latencyMilliseconds) ms")
                    LabeledContent("Mode", value: result.mode.label)
                    if let tokens = result.totalTokens {
                        LabeledContent("Tokens (usageMetadata)", value: "\(tokens)")
                    }
                }
            }

            if let message = probe.errorMessage {
                Section("Error") {
                    Text(message)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle("Diagnostics")
    }
}

/// The On-device / Cloud badge shown next to every AI result.
struct SourceBadge: View {
    let source: AnswerSource
    var compact = false

    var body: some View {
        // An explicit icon + text row: `Label` let iOS pick an icon-only layout
        // inside list rows, which hid the words "On-device" / "Cloud".
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .imageScale(.small)
            Text(source.label)
                .lineLimit(1)
        }
            .font(compact ? .caption.bold() : .subheadline.bold())
            .padding(.horizontal, compact ? 6 : 10)
            .padding(.vertical, compact ? 2 : 4)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
    }

    private var spokenLabel: String {
        source == .notUsed ? "Saved from your words, no model" : "Answered \(source.label)"
    }

    private var symbol: String {
        switch source {
        case .onDevice: "iphone"
        case .cloud: "cloud"
        case .unknown: "questionmark.circle"
        case .notUsed: "text.cursor"
        }
    }

    /// StatLab meaning colours (StatLab design system, night palette): up green,
    /// info blue, caution amber, muted grey.
    private var tint: Color {
        switch source {
        case .onDevice: Color(red: 61 / 255, green: 214 / 255, blue: 140 / 255)
        case .cloud: Color(red: 79 / 255, green: 184 / 255, blue: 245 / 255)
        case .unknown: Color(red: 161 / 255, green: 161 / 255, blue: 166 / 255)
        case .notUsed: Color(red: 255 / 255, green: 159 / 255, blue: 10 / 255)
        }
    }
}
