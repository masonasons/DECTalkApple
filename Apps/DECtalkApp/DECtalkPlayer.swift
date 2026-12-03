import Foundation
import Combine
import AVFoundation
import DECtalkKit

/// App-only preferences for voice previews (stored in the app's standard
/// UserDefaults via @AppStorage; the system-voice extension never needs them).
enum PreviewPreferences {
    /// When on, the voice editor speaks a preview shortly after any parameter changes.
    static let autoPreviewKey = "autoPreviewOnParameterChange"
    /// The phrase spoken by Test, Preview current voice, Command-Return and auto-preview.
    static let phraseKey = "previewPhrase"
    static let defaultPhrase = "DECtalk voice preview. The quick brown fox jumps over the lazy dog."
    /// How long (ms) to wait after the last change before auto-previewing, so
    /// that dragging a slider or holding an arrow key doesn't trigger a burst of
    /// previews. User-adjustable in Settings while auto-preview is on.
    static let delayKey = "autoPreviewDelayMilliseconds"
    static let defaultDelay = 300
    static let delayRange = 100...1500
    static let delayStep = 50

    static var phrase: String {
        let stored = UserDefaults.standard.string(forKey: phraseKey) ?? ""
        let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultPhrase : trimmed
    }
}

extension ClosedRange where Bound == Int {
    func clamped(_ value: Int) -> Int { Swift.min(Swift.max(value, lowerBound), upperBound) }
}

/// Drives the DECtalk synthesizer (with the shared settings) and plays its
/// audio through AVAudioEngine.
@MainActor
final class DECtalkPlayer: ObservableObject {

    /// Shared, persisted settings — also read by the system-voice extension.
    let store = DECtalkSettingsStore()

    @Published var text: String = "Hello. I am DECtalk, running natively on Apple platforms."
    /// The voice to speak with: a built-in, or one of the user's custom voices.
    @Published var selection: DECtalkVoiceSelection = .builtIn(.paul)
    @Published private(set) var isSpeaking = false
    @Published private(set) var status: String = ""

    let builtInSpeakers = DECtalkSynthesizer.Speaker.allCases

    private let synth: DECtalkSynthesizer?
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let workQueue = DispatchQueue(label: "dectalk.render", qos: .userInitiated)
    private var storeObserver: AnyCancellable?
    /// Bumped on every new playback/stop so a stale render or the completion
    /// handler of an interrupted buffer can't clobber the current one's state.
    private var playbackGeneration = 0

    init() {
        synth = DECtalkSynthesizer()
        if synth == nil { status = "Failed to load DECtalk engine." }
        engine.attach(player)
        // Re-render views observing the player (e.g. the voice picker) whenever
        // the shared settings/custom-voice list changes.
        storeObserver = store.objectWillChange.sink { [weak self] in
            self?.objectWillChange.send()
        }
    }

    /// If the selected custom voice was deleted, fall back to Perfect Paul.
    func validateSelection() {
        if case .custom(let name) = selection, store.settings.customVoices[name] == nil {
            selection = .builtIn(.paul)
        }
    }

    func speak() {
        guard let synth else { return }
        let phrase = text
        let settings = store.settings
        let voice = selection

        playbackGeneration += 1
        let generation = playbackGeneration
        isSpeaking = true
        status = "Synthesizing…"

        workQueue.async { [weak self] in
            let buffer = synth.renderBuffer(phrase, applying: settings, selection: voice)
            Task { @MainActor in self?.play(buffer, generation: generation) }
        }
    }

    /// Speak a short sample in a specific custom voice (the Voice Manager's Test,
    /// Command-Return in the editor, and auto-preview). Any preview or speech
    /// already playing is cut off, so repeated previews never stack.
    func preview(_ voice: DECtalkCustomVoice) {
        guard let synth else { return }
        let settings = store.settings
        let sample = PreviewPreferences.phrase
        player.stop()
        playbackGeneration += 1
        let generation = playbackGeneration
        isSpeaking = true
        status = "Testing \(voice.name)…"
        workQueue.async { [weak self] in
            let buffer = synth.renderBuffer(preview: voice, text: sample, applying: settings)
            Task { @MainActor in self?.play(buffer, generation: generation) }
        }
    }

    /// Speak the preview phrase in the currently selected voice with the current
    /// global settings (Settings' Preview button, Command-Return and auto-preview).
    /// Interrupts anything playing, exactly like `preview(_:)`.
    func previewSelection() {
        guard let synth else { return }
        let settings = store.settings
        let voice = selection
        let sample = PreviewPreferences.phrase
        player.stop()
        playbackGeneration += 1
        let generation = playbackGeneration
        isSpeaking = true
        status = "Previewing \(displayName(of: voice))…"
        workQueue.async { [weak self] in
            let buffer = synth.renderBuffer(sample, applying: settings, selection: voice)
            Task { @MainActor in self?.play(buffer, generation: generation) }
        }
    }

    private func displayName(of voice: DECtalkVoiceSelection) -> String {
        switch voice {
        case .builtIn(let speaker): return speaker.displayName
        case .custom(let name):     return name
        }
    }

    func stop() {
        playbackGeneration += 1
        player.stop()
        isSpeaking = false
        status = ""
    }

    private func play(_ buffer: AVAudioPCMBuffer?, generation: Int) {
        // A newer speak/preview/stop happened while this one was rendering.
        guard generation == playbackGeneration else { return }
        guard let buffer else {
            status = "Synthesis produced no audio."
            isSpeaking = false
            return
        }
        do {
            try configureSessionIfNeeded()
            engine.disconnectNodeOutput(player)
            engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
            if !engine.isRunning { try engine.start() }
            status = String(format: "Playing %.1fs", Double(buffer.frameLength) / buffer.format.sampleRate)
            player.stop()
            player.scheduleBuffer(buffer) { [weak self] in
                Task { @MainActor in
                    guard let self, generation == self.playbackGeneration else { return }
                    self.isSpeaking = false
                    self.status = ""
                }
            }
            player.play()
        } catch {
            status = "Audio error: \(error.localizedDescription)"
            isSpeaking = false
        }
    }

    private func configureSessionIfNeeded() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        #endif
    }
}
