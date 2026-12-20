import CoreMIDI
import Foundation

struct VI49KnobDef: Identifiable {
    let id: Int
    let knobNum: Int
    let defaultCC: Int
    let paramKey: String
    let label: String
    let kind: Kind

    enum Kind {
        case unipolar
        case bipolar
        case filtSource
        case volume
    }
}

struct MIDIInputDevice: Identifiable, Equatable {
    let id: MIDIUniqueID
    let endpoint: MIDIEndpointRef
    let name: String
    let manufacturer: String
    let isVI49: Bool
}

enum VI49PadBank: String, CaseIterable {
    case perf = "RUNGLER / FX"
    case presets = "PRESETS 1–16"
}

enum VI49PadChannelMode: String, CaseIterable {
    case omni = "OMNI"
    case ch10 = "CH 10"
    case ch1 = "CH 1"
}

enum MIDILearnTarget: Equatable {
    case knob(slot: Int)
    case pad(index: Int)
}

/// Native macOS CoreMIDI controller tailored for the Alesis VI49 (auto-detect + hot-plug).
/// Uses MIDI 1.0 UMP via MIDIInputPortCreateWithProtocol for rock-solid modern macOS compatibility.
@MainActor
final class AlesisVI49Controller: ObservableObject {
    static let defaultKnobs: [VI49KnobDef] = [
        VI49KnobDef(id: 0,  knobNum: 1,  defaultCC: 20, paramKey: "osc1Freq",      label: "OSC 1 Freq",   kind: .unipolar),
        VI49KnobDef(id: 1,  knobNum: 2,  defaultCC: 21, paramKey: "osc1Rungler",   label: "OSC 1 Rung",   kind: .unipolar),
        VI49KnobDef(id: 2,  knobNum: 3,  defaultCC: 22, paramKey: "crossFm",       label: "X-FM O2↔O1",   kind: .unipolar),
        VI49KnobDef(id: 3,  knobNum: 4,  defaultCC: 23, paramKey: "loopThreshold", label: "Loop / Chaos", kind: .bipolar),
        VI49KnobDef(id: 4,  knobNum: 5,  defaultCC: 24, paramKey: "osc2Freq",      label: "OSC 2 Freq",   kind: .unipolar),
        VI49KnobDef(id: 5,  knobNum: 6,  defaultCC: 25, paramKey: "osc2Rungler",   label: "OSC 2 Rung",   kind: .unipolar),
        VI49KnobDef(id: 6,  knobNum: 7,  defaultCC: 26, paramKey: "filtCutoff",    label: "Filt Cutoff",  kind: .unipolar),
        VI49KnobDef(id: 7,  knobNum: 8,  defaultCC: 27, paramKey: "filtRes",       label: "Resonance",    kind: .unipolar),
        VI49KnobDef(id: 8,  knobNum: 9,  defaultCC: 28, paramKey: "filtRungler",   label: "Filt Rung",    kind: .unipolar),
        VI49KnobDef(id: 9,  knobNum: 10, defaultCC: 29, paramKey: "filtSweep",     label: "Sweep (O2)",   kind: .unipolar),
        VI49KnobDef(id: 10, knobNum: 11, defaultCC: 30, paramKey: "filtSource",    label: "Filt Input",   kind: .filtSource),
        VI49KnobDef(id: 11, knobNum: 12, defaultCC: 31, paramKey: "volume",        label: "Master Vol",   kind: .volume)
    ]

    static let padDisplayOrder: [Int] = [
        12, 13, 14, 15,
         8,  9, 10, 11,
         4,  5,  6,  7,
         0,  1,  2,  3
    ]

    static let defaultPadNotes: [Int] = Array(36...51)

    static let perfPadLabels: [String] = [
        "BIT 1", "BIT 2", "BIT 3", "BIT 4",
        "BIT 5", "BIT 6", "BIT 7", "BIT 8",
        "8-LOOP", "CHAOS", "16-LOOP", "8/16↔127",
        "FILT MODE", "FILT SRC", "✦ MUTATE", "⚄ CHAOS"
    ]

    @Published var devices: [MIDIInputDevice] = []
    @Published var selectedDeviceId: MIDIUniqueID? = nil // nil = Auto (All MIDI Inputs)
    @Published var vi49ConnectedName: String? = nil
    @Published var lastMessageText: String = "MIDI IDLE"
    @Published var ledPulse: Bool = false
    @Published var padBank: VI49PadBank = .perf
    @Published var padChannelMode: VI49PadChannelMode = .omni
    @Published var keysToOsc1: Bool = true
    @Published var learnMode: Bool = false
    @Published var learnTarget: MIDILearnTarget? = nil
    @Published var knobCCs: [Int] = defaultKnobs.map { $0.defaultCC }
    @Published var padNotes: [Int] = defaultPadNotes
    @Published var flashedKnobSlot: Int? = nil
    @Published var flashedPadIndex: Int? = nil

    private unowned let store: BenjolinStore
    private var midiClient = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private var connectedEndpoints: [MIDIEndpointRef] = []
    private var pulseTask: Task<Void, Never>?
    private var flashTask: Task<Void, Never>?

    private let ccDefaultsKey = "benjolin_mac_vi49_knob_ccs_v1"
    private let padDefaultsKey = "benjolin_mac_vi49_pad_notes_v1"

    init(store: BenjolinStore) {
        self.store = store
        loadSavedMapping()
        setupCoreMIDI()
    }

    deinit {
        if inputPort != 0 { MIDIPortDispose(inputPort) }
        if midiClient != 0 { MIDIClientDispose(midiClient) }
    }

    // MARK: - CoreMIDI Setup & Hot-Plug

    private func setupCoreMIDI() {
        let clientStatus = MIDIClientCreateWithBlock("BenjolinMacMIDIClient" as CFString, &midiClient) { [weak self] notificationPtr in
            let msgID = notificationPtr.pointee.messageID
            if msgID == .msgSetupChanged || msgID == .msgObjectAdded || msgID == .msgObjectRemoved {
                Task { @MainActor [weak self] in
                    self?.refreshSources(announceNewVI49: true)
                }
            }
        }
        guard clientStatus == noErr else {
            lastMessageText = "COREMIDI ERR \(clientStatus)"
            return
        }

        let portStatus = MIDIInputPortCreateWithProtocol(
            midiClient,
            "BenjolinVI49In" as CFString,
            ._1_0,
            &inputPort
        ) { [weak self] eventListPtr, _ in
            // Unpack MIDI 1.0 UMP packets on CoreMIDI's high-priority thread, dispatch cleanly to MainActor
            var packetsToDispatch: [(UInt8, UInt8, UInt8)] = []
            for packetPtr in eventListPtr.unsafeSequence() {
                let wordCount = Int(packetPtr.pointee.wordCount)
                withUnsafeBytes(of: packetPtr.pointee.words) { rawBuf in
                    let words = rawBuf.bindMemory(to: UInt32.self)
                    let count = min(wordCount, words.count)
                    for i in 0..<count {
                        let w = words[i]
                        let msgType = (w >> 28) & 0xF
                        // MIDI 1.0 Channel Voice message (UMP type 0x2)
                        if msgType == 0x2 {
                            let status = UInt8((w >> 16) & 0xFF)
                            let d1 = UInt8((w >> 8) & 0xFF)
                            let d2 = UInt8(w & 0xFF)
                            packetsToDispatch.append((status, d1, d2))
                        }
                    }
                }
            }
            guard !packetsToDispatch.isEmpty else { return }
            Task { @MainActor [weak self] in
                for (st, d1, d2) in packetsToDispatch {
                    self?.handleMIDI1Message(statusByte: st, data1: d1, data2: d2)
                }
            }
        }

        guard portStatus == noErr else {
            lastMessageText = "MIDI PORT ERR \(portStatus)"
            return
        }

        refreshSources(announceNewVI49: false)
    }

    func refreshSources(announceNewVI49: Bool = false) {
        // Disconnect previously connected endpoints
        for ep in connectedEndpoints {
            MIDIPortDisconnectSource(inputPort, ep)
        }
        connectedEndpoints.removeAll()

        let prevVI49 = vi49ConnectedName
        let count = MIDIGetNumberOfSources()
        var found: [MIDIInputDevice] = []

        for i in 0..<count {
            let ep = MIDIGetSource(i)
            guard ep != 0 else { continue }
            let name = Self.stringProperty(ep, property: kMIDIPropertyDisplayName)
                ?? Self.stringProperty(ep, property: kMIDIPropertyName)
                ?? "MIDI Source \(i + 1)"
            let mfg = Self.stringProperty(ep, property: kMIDIPropertyManufacturer) ?? ""
            var uid: MIDIUniqueID = 0
            MIDIObjectGetIntegerProperty(ep, kMIDIPropertyUniqueID, &uid)
            let combined = "\(name) \(mfg)".lowercased()
            let isVI49 = combined.contains("vi49") || combined.contains("vi 49") || combined.contains("alesis")
            found.append(MIDIInputDevice(id: uid, endpoint: ep, name: name, manufacturer: mfg, isVI49: isVI49))
        }

        devices = found
        vi49ConnectedName = found.first(where: { $0.isVI49 })?.name

        // If user pinned a device that disappeared, return to Auto
        if let sel = selectedDeviceId, !found.contains(where: { $0.id == sel }) {
            selectedDeviceId = nil
        }

        // Connect all sources in Auto mode (captures both VI49 Port 1 and Port 2), or the pinned device
        for dev in found {
            if selectedDeviceId == nil || selectedDeviceId == dev.id {
                let st = MIDIPortConnectSource(inputPort, dev.endpoint, nil)
                if st == noErr {
                    connectedEndpoints.append(dev.endpoint)
                }
            }
        }

        if announceNewVI49, prevVI49 == nil, let viName = vi49ConnectedName {
            store.showToast("Alesis VI49 auto-connected (\(viName))!")
        }
    }

    private static func stringProperty(_ obj: MIDIObjectRef, property: CFString) -> String? {
        var cfStr: Unmanaged<CFString>?
        let status = MIDIObjectGetStringProperty(obj, property, &cfStr)
        guard status == noErr, let cfStr else { return nil }
        return cfStr.takeRetainedValue() as String
    }

    // MARK: - MIDI 1.0 Message Routing (Alesis VI49 Defaults + MIDI Learn)

    func handleMIDI1Message(statusByte: UInt8, data1: UInt8, data2: UInt8) {
        let status = statusByte & 0xF0
        let channel = Int(statusByte & 0x0F) + 1 // 1..16
        let d1 = Int(data1)
        let d2 = Int(data2)

        // 1. MIDI Learn capture
        if learnMode, let target = learnTarget {
            switch target {
            case .knob(let slot):
                if status == 0xB0 {
                    knobCCs[slot] = d1
                    saveMapping()
                    learnTarget = nil
                    pulse("LEARNED CC\(d1)")
                    store.showToast("Bound CC \(d1) → \(Self.defaultKnobs[slot].label)!")
                    return
                }
            case .pad(let padIdx):
                if status == 0x90 && d2 > 0 {
                    padNotes[padIdx] = d1
                    saveMapping()
                    learnTarget = nil
                    pulse("LEARNED N\(d1)")
                    store.showToast("Bound Note \(d1) → Pad \(padIdx + 1)!")
                    return
                }
            }
        }

        // 2. Control Change (12 VI49 Knobs CC 20-31, Mod Wheel CC 1, Transport CC 114-119)
        if status == 0xB0 {
            pulse("CH\(channel) CC\(d1) = \(d2)")

            var matched = false
            for slot in 0..<knobCCs.count where knobCCs[slot] == d1 {
                applyKnobSlot(slot, ccVal: d2)
                matched = true
            }
            if matched { return }

            // Mod Wheel (CC 1) -> Filter Cutoff
            if d1 == 1 {
                let norm = Double(d2) / 127.0
                store.setParams { $0.filtCutoff = norm }
                flashKnob(slot: 6)
                return
            }

            // VI49 Transport Buttons (CC 114..119)
            if d2 >= 64 {
                switch d1 {
                case 119: store.audio.start()
                case 118: store.audio.stop()
                case 115:
                    let next = store.params.loopThreshold <= -0.9 ? 0.0 : -1.0
                    store.setParams({ $0.loopThreshold = next }, snap: true)
                case 114:
                    store.saveNewExactPreset(name: "")
                case 116:
                    store.reseedCurrent()
                case 117:
                    padBank = (padBank == .perf) ? .presets : .perf
                default: break
                }
            }
            return
        }

        // 3. Note On (16 VI49 Pads Notes 36-51 + Optional Playable Keys -> OSC 1)
        if status == 0x90 && d2 > 0 {
            let chMatches: Bool
            switch padChannelMode {
            case .omni: chMatches = true
            case .ch10: chMatches = (channel == 10)
            case .ch1:  chMatches = (channel == 1)
            }

            if chMatches, let padIdx = padNotes.firstIndex(of: d1) {
                pulse("PAD \(padIdx + 1) (N\(d1) v\(d2))")
                triggerPad(padIdx)
                return
            }

            if keysToOsc1 {
                let hz = 440.0 * pow(2.0, Double(d1 - 69) / 12.0)
                let norm = BenjolinDSP.freqToOscNorm(hz)
                store.setParams { $0.osc1Freq = norm }
                flashKnob(slot: 0)
                pulse("KEY N\(d1) (\(Int(hz.rounded()))Hz)")
            }
            return
        }

        // 4. Pitch Bend (0xE0) -> Smooth ±1 Octave Bend on OSC 1
        if status == 0xE0 {
            let raw14 = ((d2 << 7) | d1) - 8192
            let bend = abs(raw14) < 96 ? 0.0 : min(1.0, max(-1.0, Double(raw14) / 8192.0))
            store.setParams { $0.pitchBend = bend }
            let st = String(format: "%+.1fst", bend * 12.0)
            pulse("BEND \(st)")
        }
    }

    func applyKnobSlot(_ slot: Int, ccVal: Int) {
        guard slot >= 0 && slot < Self.defaultKnobs.count else { return }
        let def = Self.defaultKnobs[slot]
        let norm = min(1.0, max(0.0, Double(ccVal) / 127.0))

        switch def.kind {
        case .bipolar:
            var val = (ccVal >= 63 && ccVal <= 65) ? 0.0 : (norm * 2.0 - 1.0)
            if ccVal == 0 { val = -1.0 }
            if ccVal == 127 { val = 1.0 }
            store.setParams { $0.loopThreshold = val }
        case .filtSource:
            let idx = min(4, Int((Double(ccVal) / 128.0) * 5.0))
            if store.params.filtSource != idx {
                store.setParams({ $0.filtSource = idx }, snap: true)
            }
        case .volume:
            store.setParams { $0.volume = norm }
        case .unipolar:
            store.setParams { p in
                switch def.paramKey {
                case "osc1Freq":    p.osc1Freq = norm
                case "osc1Rungler": p.osc1Rungler = norm
                case "crossFm":     p.crossFm = norm
                case "osc2Freq":    p.osc2Freq = norm
                case "osc2Rungler": p.osc2Rungler = norm
                case "filtCutoff":  p.filtCutoff = norm
                case "filtRes":     p.filtRes = norm
                case "filtRungler": p.filtRungler = norm
                case "filtSweep":   p.filtSweep = norm
                default: break
                }
            }
        }
        flashKnob(slot: slot)
    }

    func triggerPad(_ padIdx: Int) {
        flashPad(index: padIdx)

        if padBank == .presets {
            let preset: ExactPreset?
            if padIdx < 8 {
                preset = padIdx < store.factoryPresets.count ? store.factoryPresets[padIdx] : nil
            } else {
                let uIdx = padIdx - 8
                preset = uIdx < store.userPresets.count ? store.userPresets[uIdx] : nil
            }
            if let preset {
                store.applyPreset(preset, announce: true)
            } else {
                store.showToast("Saved Preset Slot \(padIdx - 7) is empty — save a preset first!")
            }
            return
        }

        // Performance & Rungler Bank
        switch padIdx {
        case 0...7:
            store.toggleShiftRegisterBit(padIdx)
        case 8:
            store.setParams({ $0.loopThreshold = -1.0 }, snap: true)
        case 9:
            store.setParams({ $0.loopThreshold = 0.0 }, snap: true)
        case 10:
            store.setParams({ $0.loopThreshold = 1.0 }, snap: true)
        case 11:
            store.setParams({ $0.stepsMode = $0.stepsMode == 0 ? 1 : 0 }, snap: true)
        case 12:
            store.setParams({ $0.filtMode = ($0.filtMode + 1) % 3 }, snap: true)
        case 13:
            store.setParams({ $0.filtSource = ($0.filtSource + 1) % 5 }, snap: true)
        case 14:
            store.mutate()
        case 15:
            store.randomizeChaos()
        default:
            break
        }
    }

    func padLabel(for padIdx: Int) -> String {
        if padBank == .perf {
            return Self.perfPadLabels[padIdx]
        }
        if padIdx < 8 {
            return "F\(padIdx + 1): \(store.factoryPresets[padIdx].name)"
        }
        let uIdx = padIdx - 8
        if uIdx < store.userPresets.count {
            return "U\(uIdx + 1): \(store.userPresets[uIdx].name)"
        }
        return "Saved Slot \(uIdx + 1)"
    }

    func ccBadge(for paramKey: String) -> (slot: Int, text: String)? {
        guard let def = Self.defaultKnobs.first(where: { $0.paramKey == paramKey }) else { return nil }
        return (def.id, "K\(def.knobNum)·CC\(knobCCs[def.id])")
    }

    // MARK: - MIDI Learn & Persistence

    func setLearnMode(_ on: Bool) {
        learnMode = on
        if !on { learnTarget = nil }
    }

    func selectLearnTarget(_ target: MIDILearnTarget) {
        if !learnMode { learnMode = true }
        learnTarget = target
        switch target {
        case .knob(let slot):
            store.showToast("MIDI Learn: Turn any knob on your VI49 to assign \"\(Self.defaultKnobs[slot].label)\"")
        case .pad(let idx):
            store.showToast("MIDI Learn: Tap any pad on your VI49 to assign Pad \(idx + 1)")
        }
    }

    func resetVI49Defaults() {
        knobCCs = Self.defaultKnobs.map { $0.defaultCC }
        padNotes = Self.defaultPadNotes
        saveMapping()
        setLearnMode(false)
        store.showToast("Restored Alesis VI49 factory defaults (CC 20–31, Pads 36–51)")
    }

    private func loadSavedMapping() {
        if let savedCCs = UserDefaults.standard.array(forKey: ccDefaultsKey) as? [Int], savedCCs.count == 12 {
            knobCCs = savedCCs
        }
        if let savedPads = UserDefaults.standard.array(forKey: padDefaultsKey) as? [Int], savedPads.count == 16 {
            padNotes = savedPads
        }
    }

    private func saveMapping() {
        UserDefaults.standard.set(knobCCs, forKey: ccDefaultsKey)
        UserDefaults.standard.set(padNotes, forKey: padDefaultsKey)
    }

    private func pulse(_ text: String) {
        lastMessageText = text
        ledPulse = true
        pulseTask?.cancel()
        pulseTask = Task {
            try? await Task.sleep(nanoseconds: 140_000_000)
            if !Task.isCancelled { ledPulse = false }
        }
    }

    private func flashKnob(slot: Int) {
        flashedKnobSlot = slot
        flashTask?.cancel()
        flashTask = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            if !Task.isCancelled { flashedKnobSlot = nil }
        }
    }

    private func flashPad(index: Int) {
        flashedPadIndex = index
        Task {
            try? await Task.sleep(nanoseconds: 170_000_000)
            if flashedPadIndex == index { flashedPadIndex = nil }
        }
    }
}
