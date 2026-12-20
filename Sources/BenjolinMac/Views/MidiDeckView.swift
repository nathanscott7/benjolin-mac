import CoreMIDI
import SwiftUI

/// Native CoreMIDI Alesis VI49 control deck (16-pad 4x4 grid, 12-knob CC map, hot-plug status, MIDI Learn).
struct MidiDeckView: View {
    @ObservedObject var store: BenjolinStore
    @ObservedObject var audio: AudioEngineManager
    @ObservedObject var midi: AlesisVI49Controller

    @State private var expanded: Bool = true

    private var statusTitle: String {
        if midi.vi49ConnectedName != nil { return "ALESIS VI49 • CONNECTED" }
        if !midi.devices.isEmpty { return "COREMIDI READY • \(midi.devices.count) DEVICE\(midi.devices.count > 1 ? "S" : "")" }
        return "ALESIS VI49 • PLUG IN USB"
    }

    var body: some View {
        VStack(spacing: 10) {
            // Top Status & Controls Row
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(midi.ledPulse ? StorybookTheme.yellowBtn : (!midi.devices.isEmpty ? StorybookTheme.emeraldBtn : Color(hex: 0xB8C4C2)))
                        .frame(width: 9, height: 9)
                        .overlay(Circle().strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
                        .scaleEffect(midi.ledPulse ? 1.25 : 1.0)
                        .animation(.easeOut(duration: 0.1), value: midi.ledPulse)

                    Text(statusTitle)
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .foregroundColor(StorybookTheme.ink)
                        .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(StorybookTheme.cream)
                        .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
                )

                // MIDI Source Picker
                Picker("MIDI Input", selection: Binding(
                    get: { midi.selectedDeviceId ?? -1 },
                    set: { newVal in
                        midi.selectedDeviceId = (newVal == -1) ? nil : newVal
                        midi.refreshSources()
                    }
                )) {
                    Text(midi.vi49ConnectedName != nil ? "Auto: \(midi.vi49ConnectedName!) (+ All)" : "All CoreMIDI Inputs (VI49 Auto)")
                        .tag(MIDIUniqueID(-1))
                    ForEach(midi.devices) { dev in
                        Text(dev.manufacturer.isEmpty ? dev.name : "\(dev.name) [\(dev.manufacturer)]")
                            .tag(dev.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 230)

                Text(midi.lastMessageText)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(StorybookTheme.inkSoft)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .frame(minWidth: 120)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.85))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
                    )

                Spacer()

                Button("Scan MIDI") {
                    midi.refreshSources(announceNewVI49: true)
                    store.showToast("Scanned CoreMIDI (\(midi.devices.count) source\(midi.devices.count == 1 ? "" : "s"))")
                }
                .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))

                Button(midi.learnMode ? "◉ Learning… (Done)" : "◎ MIDI Learn") {
                    midi.setLearnMode(!midi.learnMode)
                }
                .buttonStyle(ChunkyButtonStyle(fill: midi.learnMode ? Color(hex: 0xFF7FA8) : StorybookTheme.cream, compact: true))

                Button(expanded ? "▾ Hide Map" : "▸ Show Map") {
                    expanded.toggle()
                }
                .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))
            }

            if expanded {
                Rectangle()
                    .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                    .foregroundColor(StorybookTheme.ink.opacity(0.22))
                    .frame(height: 1)

                HStack(alignment: .top, spacing: 14) {
                    // Left: 16 Pads (4x4 VI49 Layout)
                    VStack(spacing: 9) {
                        HStack {
                            Text("VI49 16 PADS (NOTES 36–51)")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                            Spacer()
                            CartoonSegmentedPicker(
                                options: VI49PadBank.allCases.map { ($0, $0.rawValue) },
                                selection: $midi.padBank,
                                activeFill: StorybookTheme.yellowBtn
                            )
                            .frame(width: 205)
                        }

                        let padCols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
                        LazyVGrid(columns: padCols, spacing: 6) {
                            ForEach(AlesisVI49Controller.padDisplayOrder, id: \.self) { padIdx in
                                padButton(padIdx: padIdx)
                            }
                        }

                        HStack(spacing: 10) {
                            Text("PAD CH:")
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundColor(StorybookTheme.inkSoft)

                            CartoonSegmentedPicker(
                                options: VI49PadChannelMode.allCases.map { ($0, $0.rawValue) },
                                selection: $midi.padChannelMode,
                                activeFill: StorybookTheme.yellowBtn
                            )
                            .frame(width: 175)

                            Spacer()

                            Toggle(isOn: $midi.keysToOsc1) {
                                Text("Keys → OSC 1")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                            }
                            .toggleStyle(.checkbox)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color(hex: 0xFFEFA8))
                                    .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 2))
                            )
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(StorybookTheme.cream)
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.4))
                    )

                    // Right: 12 Knobs CC 20-31 Map
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("VI49 12 KNOBS (DEFAULT CC 20–31)")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                            Spacer()
                            Button("↺ VI49 Defaults") {
                                midi.resetVI49Defaults()
                            }
                            .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))
                        }

                        let knobCols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
                        LazyVGrid(columns: knobCols, spacing: 6) {
                            ForEach(AlesisVI49Controller.defaultKnobs) { def in
                                knobCell(def: def)
                            }
                        }

                        Text("Also auto-mapped: Mod Wheel (CC1) → Cutoff • Pitch Wheel → OSC 1 ±1 Oct • Transport: Play (CC119) Sound On, Stop (CC118) Standby, Loop (CC115) 8-Loop/Chaos, Rec (CC114) Quick-Save, Rew (CC116) Reseed, Fwd (CC117) Switch Pad Bank.")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundColor(StorybookTheme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(StorybookTheme.cream)
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.4))
                    )
                }
            }
        }
        .padding(14)
        .celCard(fill: StorybookTheme.midiDeckBg, radius: 22, stroke: 3.2, shadow: 6)
    }

    @ViewBuilder
    private func padButton(padIdx: Int) -> some View {
        let isHit = (midi.flashedPadIndex == padIdx)
        let isLearning = (midi.learnMode && midi.learnTarget == .pad(index: padIdx))
        let isBitOn = (midi.padBank == .perf && padIdx < 8 && padIdx < audio.telemetry.reg.count && audio.telemetry.reg[padIdx] != 0)
        let isPresetActive: Bool = {
            guard midi.padBank == .presets else { return false }
            let p: ExactPreset? = padIdx < 8
                ? (padIdx < store.factoryPresets.count ? store.factoryPresets[padIdx] : nil)
                : ((padIdx - 8) < store.userPresets.count ? store.userPresets[padIdx - 8] : nil)
            return p != nil && p?.id == store.activePresetId
        }()

        let bg: Color = isHit ? StorybookTheme.yellowBtn
            : (isLearning ? Color(hex: 0xFFE066)
            : (isBitOn ? Color(hex: 0xFFC7DC)
            : (isPresetActive ? Color(hex: 0xB9FCE2) : .white)))

        Button {
            if midi.learnMode {
                midi.selectLearnTarget(.pad(index: padIdx))
            } else {
                midi.triggerPad(padIdx)
            }
        } label: {
            VStack(spacing: 2) {
                Text("P\(padIdx + 1) · N\(midi.padNotes[padIdx])")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(StorybookTheme.inkSoft)
                Text(midi.padLabel(for: padIdx))
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .padding(.horizontal, 4)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(StorybookTheme.ink)
                        .offset(y: isHit ? 0 : 2.5)
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(bg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(StorybookTheme.ink, lineWidth: 2.2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
                                .foregroundColor(isLearning ? Color(hex: 0xFF5C93) : .clear)
                        )
                        .offset(y: isHit ? 2.5 : 0)
                }
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func knobCell(def: VI49KnobDef) -> some View {
        let isHit = (midi.flashedKnobSlot == def.id)
        let isLearning = (midi.learnMode && midi.learnTarget == .knob(slot: def.id))
        let bg: Color = isLearning ? Color(hex: 0xFF9EC0) : (isHit ? StorybookTheme.mintLed : .white)

        Button {
            midi.selectLearnTarget(.knob(slot: def.id))
        } label: {
            VStack(alignment: .leading, spacing: 1.5) {
                HStack {
                    Text("KNOB \(def.knobNum)")
                    Spacer()
                    Text("CC \(midi.knobCCs[def.id])")
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(StorybookTheme.inkSoft)

                Text(def.label)
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.ink)
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(bg)
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
            )
        }
        .buttonStyle(.plain)
        .help("Click to MIDI-Learn \(def.label)")
    }
}
