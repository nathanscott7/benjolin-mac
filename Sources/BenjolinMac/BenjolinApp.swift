import AppKit
import SwiftUI

final class BenjolinAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure foreground activation even when launched directly via `swift run`
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct BenjolinMacApp: App {
    @NSApplicationDelegateAdaptor(BenjolinAppDelegate.self) var appDelegate
    @StateObject private var audio: AudioEngineManager
    @StateObject private var store: BenjolinStore
    @StateObject private var midi: AlesisVI49Controller

    init() {
        let audioMgr = AudioEngineManager()
        let storeMgr = BenjolinStore(audio: audioMgr)
        let midiMgr = AlesisVI49Controller(store: storeMgr)
        _audio = StateObject(wrappedValue: audioMgr)
        _store = StateObject(wrappedValue: storeMgr)
        _midi = StateObject(wrappedValue: midiMgr)
    }

    var body: some Scene {
        WindowGroup("BENJOLIN — Chaotic Rungler Synthesizer") {
            ContentView(store: store, audio: audio, midi: midi)
                .frame(minWidth: 1020, idealWidth: 1140, minHeight: 760, idealHeight: 920)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("Synth") {
                Button(audio.isRunning ? "Power Off (Standby)" : "Power On (Start Sound)") {
                    audio.togglePower()
                }
                .keyboardShortcut("p", modifiers: [.command])

                Divider()

                Button("Mutate Chaos ±10%") {
                    store.mutate()
                }
                .keyboardShortcut("m", modifiers: [.command])

                Button("Roll Random Chaos") {
                    store.randomizeChaos()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Reseed Shift Register") {
                    store.reseedCurrent()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Divider()

                Button("Quick-Save Exact Preset") {
                    store.saveNewExactPreset(name: "")
                }
                .keyboardShortcut("s", modifiers: [.command])

                Button("Import Preset JSON…") {
                    store.importPresetsWithPanel()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Export Preset Bank…") {
                    store.exportBankWithPanel()
                }
                .keyboardShortcut("e", modifiers: [.command])

                Divider()

                Button("Rescan CoreMIDI (Alesis VI49)") {
                    midi.refreshSources(announceNewVI49: true)
                }
                .keyboardShortcut("k", modifiers: [.command])
            }
        }
    }
}
