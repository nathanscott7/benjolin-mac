import AppKit
import Foundation
import UniformTypeIdentifiers

/// Central state & Exact Preset Vault manager for the native macOS Benjolin app.
@MainActor
final class BenjolinStore: ObservableObject {
    @Published var params: BenjolinParams = BenjolinFactoryPresets.all[0].params
    @Published var activePresetId: String? = BenjolinFactoryPresets.all[0].id
    @Published var userPresets: [ExactPreset] = []
    @Published var restoreExactSeed: Bool = true
    @Published var compareActive: Bool = false
    @Published var toastMessage: String? = nil
    @Published var scopeMode: ScopeMode = .wave

    enum ScopeMode: String, CaseIterable {
        case wave = "WAVE"
        case attractor = "ATTRACTOR"
    }

    let audio: AudioEngineManager
    private var lastLoadedSnapshot: (params: BenjolinParams, seed: BenjolinSeedState)?
    private var compareBackup: (params: BenjolinParams, seed: BenjolinSeedState)?
    private var toastTask: Task<Void, Never>?

    let factoryPresets: [ExactPreset] = BenjolinFactoryPresets.all

    private var presetsFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Benjolin", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("exact_presets.json")
    }

    init(audio: AudioEngineManager) {
        self.audio = audio
        self.userPresets = loadUserPresetsFromDisk()
        applyPreset(factoryPresets[0], announce: false)
    }

    // MARK: - Parameter Updates

    func setParams(_ update: (inout BenjolinParams) -> Void, snap: Bool = false) {
        update(&params)
        audio.updateParams(params, snap: snap)
    }

    func toggleShiftRegisterBit(_ index: Int) {
        audio.toggleShiftRegisterBit(index)
    }

    func mutate() {
        setParams { p in
            func nudge(_ v: Double) -> Double {
                min(1.0, max(0.0, v + Double.random(in: -0.10...0.10)))
            }
            p.osc1Freq = nudge(p.osc1Freq)
            p.osc1Rungler = nudge(p.osc1Rungler)
            p.osc2Freq = nudge(p.osc2Freq)
            p.osc2Rungler = nudge(p.osc2Rungler)
            p.filtCutoff = nudge(p.filtCutoff)
            p.filtRes = nudge(p.filtRes)
            p.filtRungler = nudge(p.filtRungler)
            p.filtSweep = nudge(p.filtSweep)
        }
        showToast("Mutated chaos state ±10%")
    }

    func randomizeChaos() {
        var next = params
        next.osc1Freq = Double.random(in: 0.22...0.90)
        next.osc1Rungler = Double.random(in: 0.0...0.82)
        next.osc2Freq = Double.random(in: 0.18...0.73)
        next.osc2Rungler = Double.random(in: 0.0...0.72)
        next.crossFm = Bool.random() && Double.random(in: 0...1) < 0.7 ? Double.random(in: 0.0...0.35) : 0.0
        next.filtCutoff = Double.random(in: 0.22...0.87)
        next.filtRes = Double.random(in: 0.35...0.95)
        next.filtRungler = Double.random(in: 0.0...0.85)
        next.filtSweep = Double.random(in: 0.0...0.65)
        let loopRoll = Double.random(in: 0...1)
        next.loopThreshold = loopRoll < 0.25 ? -1.0 : (loopRoll < 0.5 ? 1.0 : Double.random(in: -0.3...0.3))
        next.stepsMode = Bool.random() ? 1 : 0
        next.clockRate = Double.random(in: 0...1) < 0.3 ? 1 : 0
        next.dacTaps = Double.random(in: 0...1) < 0.4 ? 1 : 0
        next.runglerInvert = Double.random(in: 0...1) < 0.25 ? 1 : 0
        next.filtMode = Int.random(in: 0...2)
        next.filtSource = Int.random(in: 0...3)
        next.pitchBend = 0.0

        var reg = (0..<8).map { _ in Bool.random() ? 1 : 0 }
        if !reg.contains(1) { reg[0] = 1 }
        let seed = BenjolinSeedState(
            reg: reg,
            phase1: Double.random(in: 0...1),
            phase2: Double.random(in: 0...1),
            prevPul2: 0
        )

        params = next
        activePresetId = nil
        audio.updateParams(params, snap: true)
        audio.loadExactSeed(seed)
        showToast("Rolled fresh Benjolin chaos patch!")
    }

    func reseedCurrent() {
        guard let snap = lastLoadedSnapshot else { return }
        audio.loadExactSeed(snap.seed)
        showToast("Restored exact shift register & phase seed")
    }

    func toggleCompareAB() {
        guard let saved = lastLoadedSnapshot else { return }
        if !compareActive {
            compareBackup = (params, audio.currentExactSeedState())
            params = saved.params
            audio.updateParams(params, snap: true)
            if restoreExactSeed { audio.loadExactSeed(saved.seed) }
            compareActive = true
        } else if let live = compareBackup {
            params = live.params
            audio.updateParams(params, snap: true)
            if restoreExactSeed { audio.loadExactSeed(live.seed) }
            compareActive = false
        }
    }

    // MARK: - Exact Preset Vault

    var activeIsUserPreset: Bool {
        guard let id = activePresetId else { return false }
        return userPresets.contains { $0.id == id }
    }

    func captureCurrentExactPreset(name: String) -> ExactPreset {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "Benjolin Patch #\(userPresets.count + 1)" : String(trimmed.prefix(48))
        let tag: String
        if params.loopThreshold <= -0.96 { tag = "8-Loop" }
        else if params.loopThreshold >= 0.96 { tag = "16-Loop" }
        else if params.stepsMode == 1 { tag = "127-LFSR" }
        else { tag = "Chaos" }

        var cleanParams = params
        cleanParams.pitchBend = 0.0

        return ExactPreset(
            id: "usr-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
            name: finalName,
            tag: tag,
            factory: false,
            savedAt: ISO8601DateFormatter().string(from: Date()),
            params: cleanParams,
            seedState: audio.currentExactSeedState()
        )
    }

    func saveNewExactPreset(name: String) {
        let preset = captureCurrentExactPreset(name: name)
        userPresets.insert(preset, at: 0)
        activePresetId = preset.id
        lastLoadedSnapshot = (preset.params, preset.seedState)
        persistUserPresetsToDisk()
        showToast("Saved exact preset \"\(preset.name)\"!")
    }

    func overwriteActiveUserPreset() {
        guard let id = activePresetId,
              let idx = userPresets.firstIndex(where: { $0.id == id }) else { return }
        let old = userPresets[idx]
        var updated = captureCurrentExactPreset(name: old.name)
        updated.id = old.id
        userPresets[idx] = updated
        lastLoadedSnapshot = (updated.params, updated.seedState)
        persistUserPresetsToDisk()
        showToast("Overwrote exact preset \"\(updated.name)\"!")
    }

    func renameUserPreset(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = userPresets.firstIndex(where: { $0.id == id }) else { return }
        userPresets[idx].name = String(trimmed.prefix(48))
        persistUserPresetsToDisk()
        showToast("Renamed to \"\(userPresets[idx].name)\"")
    }

    func deleteUserPreset(id: String) {
        guard let idx = userPresets.firstIndex(where: { $0.id == id }) else { return }
        let removed = userPresets.remove(at: idx)
        if activePresetId == id { activePresetId = nil }
        persistUserPresetsToDisk()
        showToast("Deleted \"\(removed.name)\"")
    }

    func applyPreset(_ preset: ExactPreset, announce: Bool = true) {
        activePresetId = preset.id
        compareActive = false
        compareBackup = nil
        lastLoadedSnapshot = (preset.params, preset.seedState)
        params = preset.params
        audio.updateParams(params, snap: true)
        if restoreExactSeed {
            audio.loadExactSeed(preset.seedState)
        }
        if announce {
            showToast("Loaded \"\(preset.name)\"\(restoreExactSeed ? " (exact register + phase)" : "")")
        }
    }

    // MARK: - Native macOS Disk Persistence & JSON Import/Export

    private func loadUserPresetsFromDisk() -> [ExactPreset] {
        guard let data = try? Data(contentsOf: presetsFileURL),
              let decoded = try? JSONDecoder().decode([ExactPreset].self, from: data) else {
            return []
        }
        return decoded
    }

    private func persistUserPresetsToDisk() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(userPresets) {
            try? data.write(to: presetsFileURL, options: .atomic)
        }
    }

    func copyPresetJSON(_ preset: ExactPreset? = nil) {
        let target: ExactPreset
        if let preset {
            target = preset
        } else {
            let activeName = (factoryPresets + userPresets).first(where: { $0.id == activePresetId })?.name ?? "Custom Benjolin"
            target = captureCurrentExactPreset(name: activeName)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(target), let str = String(data: data, encoding: .utf8) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(str, forType: .string)
            showToast("Copied \"\(target.name)\" JSON to clipboard!")
        }
    }

    func exportBankWithPanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "benjolin-exact-presets.json"
        panel.title = "Export Benjolin Exact Preset Bank"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let list = userPresets.isEmpty ? [captureCurrentExactPreset(name: "Current Benjolin")] : userPresets
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try encoder.encode(list)
            try data.write(to: url, options: .atomic)
            showToast("Exported \(list.count) exact preset(s)!")
        } catch {
            showToast("Export failed: \(error.localizedDescription)")
        }
    }

    func importPresetsWithPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.title = "Import Benjolin Exact Preset / Bank JSON"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            var imported: [ExactPreset] = []
            if let arr = try? decoder.decode([ExactPreset].self, from: data) {
                imported = arr
            } else if let single = try? decoder.decode(ExactPreset.self, from: data) {
                imported = [single]
            } else {
                showToast("Invalid Benjolin preset JSON file.")
                return
            }
            var lastLoaded: ExactPreset?
            for var item in imported {
                item.id = "usr-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))"
                item.factory = false
                userPresets.insert(item, at: 0)
                lastLoaded = item
            }
            persistUserPresetsToDisk()
            if let lastLoaded { applyPreset(lastLoaded, announce: false) }
            showToast("Imported \(imported.count) exact preset(s)!")
        } catch {
            showToast("Import failed: \(error.localizedDescription)")
        }
    }

    func showToast(_ msg: String) {
        toastMessage = msg
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }
}
