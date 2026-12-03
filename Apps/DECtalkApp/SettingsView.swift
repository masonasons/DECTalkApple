import SwiftUI
import DECtalkKit

/// Global DECtalk controls: rate, volume, SPF and pauses that apply to every
/// voice. Per-voice `[:dv]` design now lives in the Voice Manager, so this
/// screen no longer lists the 28 voice parameters.
struct SettingsView: View {
    @ObservedObject var store: DECtalkSettingsStore
    /// Speaks previews of the selected voice with the global settings being edited.
    let player: DECtalkPlayer

    @AppStorage(PreviewPreferences.autoPreviewKey) private var autoPreview = false
    @AppStorage(PreviewPreferences.phraseKey) private var previewPhrase = PreviewPreferences.defaultPhrase
    @AppStorage(PreviewPreferences.delayKey) private var previewDelay = PreviewPreferences.defaultDelay
    /// The pending (debounced) auto-preview; replaced on every change.
    @State private var autoPreviewTask: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                Button {
                    previewNow()
                } label: { Label("Preview current voice", systemImage: "play.fill") }
                // Command-Return: preview the selected voice with the global
                // settings as currently set, from anywhere in Settings.
                .keyboardShortcut(.return, modifiers: .command)
                .help("Preview the selected voice with these settings (⌘Return)")
                .accessibilityHint("Speaks a preview of the selected voice with these settings. Shortcut: Command-Return.")
                Toggle("Auto-preview when a voice parameter changes", isOn: $autoPreview)
                if autoPreview {
                    PreviewDelaySlider(value: $previewDelay)
                }
                TextField("Preview phrase", text: $previewPhrase, axis: .vertical)
                    .lineLimit(1...3)
                Button("Restore default phrase") {
                    previewPhrase = PreviewPreferences.defaultPhrase
                }
                .disabled(previewPhrase == PreviewPreferences.defaultPhrase)
            } header: {
                Text("Voice preview")
            } footer: {
                Text("Press Command-Return here or in the voice editor to hear a preview at any time. With auto-preview on, moving a slider in the voice editor or a global slider below cuts off any preview that is playing, and the phrase is spoken again once you pause for the preview delay.")
            }

            Section {
                ForEach(DECtalkGlobalParameter.all) { param in
                    GlobalSliderRow(param: param, value: globalBinding(param))
                }
                Toggle("Honor VoiceOver pauses", isOn: Binding(
                    get: { store.settings.honorVoiceOverPauses },
                    set: { store.settings.honorVoiceOverPauses = $0 }))
            } header: {
                Text("Global — applies to every voice")
            } footer: {
                Text("Converts VoiceOver's SSML breaks into DECtalk [:slnc] silence between spoken items.")
            }

            Section {
                Button("Reset all global settings", role: .destructive) {
                    let voices = store.settings.customVoices   // keep the user's voices
                    store.resetToDefaults()
                    store.settings.customVoices = voices
                }
            } footer: {
                Text("Design and manage individual voices in the Voice Manager. This resets only the global sliders above.")
            }
        }
        #if os(macOS)
        .formStyle(.grouped)
        #endif
        // Single-argument onChange keeps the macOS 13 / iOS 16 deployment target.
        // Only the global sliders preview; the toggle, phrase and delay don't.
        .onChange(of: store.settings.rate) { _ in scheduleAutoPreview() }
        .onChange(of: store.settings.volume) { _ in scheduleAutoPreview() }
        .onChange(of: store.settings.spf) { _ in scheduleAutoPreview() }
        .onChange(of: store.settings.sentencePause) { _ in scheduleAutoPreview() }
        .onChange(of: store.settings.commaPause) { _ in scheduleAutoPreview() }
        .onDisappear { autoPreviewTask?.cancel() }
    }

    /// Preview immediately, dropping any auto-preview still waiting to fire.
    private func previewNow() {
        autoPreviewTask?.cancel()
        autoPreviewTask = nil
        player.previewSelection()
    }

    /// Interrupt, then debounce — same behavior as the voice editor: the moment a
    /// global parameter changes, any preview still playing is cut off, and a
    /// fresh one is spoken once the user pauses for the preview delay.
    private func scheduleAutoPreview() {
        autoPreviewTask?.cancel()
        guard autoPreview else { autoPreviewTask = nil; return }
        player.stop()
        let delay = PreviewPreferences.delayRange.clamped(previewDelay)
        autoPreviewTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(delay))
            guard !Task.isCancelled else { return }
            player.previewSelection()
        }
    }

    private func globalBinding(_ p: DECtalkGlobalParameter) -> Binding<Int> {
        switch p.key {
        case "rate":          return Binding(get: { store.settings.rate },          set: { store.settings.rate = $0 })
        case "volume":        return Binding(get: { store.settings.volume },        set: { store.settings.volume = $0 })
        case "spf":           return Binding(get: { store.settings.spf },           set: { store.settings.spf = $0 })
        case "sentencePause": return Binding(get: { store.settings.sentencePause }, set: { store.settings.sentencePause = $0 })
        case "commaPause":    return Binding(get: { store.settings.commaPause },    set: { store.settings.commaPause = $0 })
        default:              return .constant(0)
        }
    }
}

/// How long auto-preview waits after the last parameter change before speaking.
/// Laid out like the other slider rows; moves in 50 ms steps.
struct PreviewDelaySlider: View {
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Preview delay")
                Spacer()
                Text("\(value) ms").monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(get: { Double(value) },
                               set: { value = PreviewPreferences.delayRange.clamped(Int($0.rounded())) }),
                in: Double(PreviewPreferences.delayRange.lowerBound)...Double(PreviewPreferences.delayRange.upperBound),
                step: Double(PreviewPreferences.delayStep)) {
                Text("Preview delay")
            }
            .labelsHidden()
            .accessibilityValue("\(value) milliseconds")
        }
    }
}

/// A labelled slider for an always-on global parameter.
struct GlobalSliderRow: View {
    let param: DECtalkGlobalParameter
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(param.name)
                Spacer()
                Text("\(value)\(param.unit.isEmpty ? "" : " " + param.unit)")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(get: { Double(value) },
                               set: { value = Int($0.rounded()) }),
                in: Double(param.range.lowerBound)...Double(param.range.upperBound))
        }
    }
}

/// A labelled slider for one `[:dv]` voice parameter, editing a raw Int value in
/// the parameter's engine range. Used by the Voice Manager's editor.
struct VoiceParameterSlider: View {
    let param: DECtalkParameter
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(param.name)
                Spacer()
                Text("\(value)\(param.unit.isEmpty ? "" : " " + param.unit)")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(get: { Double(value) },
                               set: { value = param.clamp(Int($0.rounded())) }),
                in: Double(param.range.lowerBound)...Double(param.range.upperBound))
        }
    }
}
