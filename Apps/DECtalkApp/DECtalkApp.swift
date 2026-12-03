import AVFoundation
import SwiftUI

@main
struct DECtalkApp: App {
    init() {
        // The system caches each synthesizer's voice list. Ask it to re-query
        // the extension on every launch so custom voices saved in the shared
        // settings (including ones written outside Voice Manager) appear as
        // system voices without waiting for the next save.
        AVSpeechSynthesisProviderVoice.updateSpeechVoices()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 420, minHeight: 380)
        }
        #if os(macOS)
        .windowResizability(.contentSize)
        #endif
    }
}
