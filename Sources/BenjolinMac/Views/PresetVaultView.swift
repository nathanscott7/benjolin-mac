import SwiftUI

/// Exact Preset Vault with factory patches, persistent user exact presets, native JSON import/export, and parameter inspector.
struct PresetVaultView: View {
    @ObservedObject var store: BenjolinStore
    @ObservedObject var audio: AudioEngineManager

    @State private var newPresetName: String = ""
    @State private var inspectorExpanded: Bool = false
    @State private var renamingPreset: ExactPreset? = nil
    @State private var renameDraft: String = ""

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack(spacing: 10) {
                Text("✦ Exact Preset Vault")
                    .font(.system(size: 18, weight: .black, design: .rounded))

                Toggle(isOn: $store.restoreExactSeed) {
                    Text("Exact Register & Phase Recall")
                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                }
                .toggleStyle(.checkbox)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color(hex: 0xFFEFA8))
                        .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 2.2))
                )

                Spacer()

                Button("Copy Preset JSON") { store.copyPresetJSON() }
                    .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))

                Button("Import JSON") { store.importPresetsWithPanel() }
                    .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))

                Button("Export Bank") { store.exportBankWithPanel() }
                    .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))
            }

            // Save Bar
            HStack(spacing: 9) {
                TextField("Name your exact preset (e.g. Crystal Rungler Loop)...", text: $newPresetName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.white)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
                    )
                    .onSubmit {
                        store.saveNewExactPreset(name: newPresetName)
                        newPresetName = ""
                    }

                Button("★ Save Exact Preset") {
                    store.saveNewExactPreset(name: newPresetName)
                    newPresetName = ""
                }
                .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.mintLed))

                if store.activeIsUserPreset {
                    Button("↻ Overwrite Selected") {
                        store.overwriteActiveUserPreset()
                    }
                    .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.yellowBtn, compact: true))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: 0xF4EBFF))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
            )

            // Two Columns: Factory vs Saved User Presets
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("STORYBOOK FACTORY PATCHES")
                        Spacer()
                        Text("\(store.factoryPresets.count) PATCHES")
                    }
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.inkSoft)

                    let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(store.factoryPresets) { preset in
                            presetCard(preset)
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("YOUR SAVED EXACT PRESETS")
                        Spacer()
                        Text("\(store.userPresets.count) SAVED")
                    }
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.inkSoft)

                    if store.userPresets.isEmpty {
                        Text("No saved presets yet — dial in a sound, name it above, and click ★ Save Exact Preset!")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundColor(StorybookTheme.inkSoft)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(22)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.white.opacity(0.7))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                                            .foregroundColor(StorybookTheme.ink.opacity(0.35))
                                    )
                            )
                    } else {
                        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(store.userPresets) { preset in
                                presetCard(preset)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }

            // Collapsible Exact Parameter & Shift Register Inspector
            DisclosureGroup(isExpanded: $inspectorExpanded) {
                let items = inspectorEntries()
                let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(items, id: \.0) { label, val in
                        HStack {
                            Text(label)
                                .foregroundColor(StorybookTheme.inkSoft)
                            Spacer()
                            Text(val)
                                .fontWeight(.heavy)
                        }
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(.white)
                                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 1.6))
                        )
                    }
                }
                .padding(.top, 8)
            } label: {
                Text("EXACT PARAMETER & SHIFT REGISTER SNAPSHOT")
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.ink)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color(hex: 0xFFF2CF))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
            )
        }
        .padding(15)
        .celCard(fill: StorybookTheme.cream, radius: 24, stroke: 3.2, shadow: 7)
        .sheet(item: $renamingPreset) { target in
            VStack(spacing: 14) {
                Text("Rename Exact Preset")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                TextField("Preset name", text: $renameDraft)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 280)
                HStack {
                    Button("Cancel") { renamingPreset = nil }
                    Button("Save") {
                        store.renameUserPreset(id: target.id, newName: renameDraft)
                        renamingPreset = nil
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func presetCard(_ preset: ExactPreset) -> some View {
        let isActive = (preset.id == store.activePresetId)
        VStack(alignment: .leading, spacing: 5) {
            Text(preset.name)
                .font(.system(size: 12.5, weight: .black, design: .rounded))
                .foregroundColor(StorybookTheme.ink)
                .lineLimit(1)

            HStack(spacing: 6) {
                Text(preset.tag)
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1.5)
                    .background(
                        Capsule()
                            .fill(Color(hex: 0xFFF3C4))
                            .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.6))
                    )
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text("SR:\(preset.seedState.registerString) • \(preset.filterModeLabel) \(Int((preset.params.filtRes * 100).rounded()))%Q")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(StorybookTheme.inkSoft)
                    .lineLimit(1)
            }

            if !preset.factory {
                HStack(spacing: 5) {
                    miniActionBtn("Rename") {
                        renameDraft = preset.name
                        renamingPreset = preset
                    }
                    miniActionBtn("Copy JSON") {
                        store.copyPresetJSON(preset)
                    }
                    miniActionBtn("Delete", tint: Color(hex: 0xFF8E9B)) {
                        store.deleteUserPreset(id: preset.id)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(StorybookTheme.ink)
                    .offset(y: 3)
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isActive ? Color(hex: 0xC9FCE9) : .white)
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
            }
        )
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .onTapGesture {
            store.applyPreset(preset, announce: true)
        }
    }

    private func miniActionBtn(_ title: String, tint: Color = StorybookTheme.cream, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundColor(StorybookTheme.ink)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(tint)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 1.6))
                )
        }
        .buttonStyle(.plain)
    }

    private func inspectorEntries() -> [(String, String)] {
        let p = store.params
        let s = audio.telemetry.seedState
        let modes = ["LP", "BP", "HP"]
        let srcs = ["PWM", "XOR", "MIX", "TRI", "SINE"]
        return [
            ("O1 FREQ", String(format: "%.4f", p.osc1Freq)),
            ("O1 RUN", String(format: "%.4f", p.osc1Rungler)),
            ("O2 FREQ", String(format: "%.4f", p.osc2Freq)),
            ("O2 RUN", String(format: "%.4f", p.osc2Rungler)),
            ("X-FM", String(format: "%.4f", p.crossFm)),
            ("CUTOFF", String(format: "%.4f", p.filtCutoff)),
            ("RESONANCE", String(format: "%.4f", p.filtRes)),
            ("FIL RUN", String(format: "%.4f", p.filtRungler)),
            ("FIL SWEEP", String(format: "%.4f", p.filtSweep)),
            ("LOOP/CHAOS", String(format: "%.4f", p.loopThreshold)),
            ("MODE", modes[min(2, max(0, p.filtMode))]),
            ("SOURCE", srcs[min(4, max(0, p.filtSource))]),
            ("STEPS", p.stepsMode == 1 ? "127 LFSR" : "8/16"),
            ("CLK / TAPS", "\(p.clockRate == 1 ? "2x" : "1x") • \(p.dacTaps == 1 ? "247" : "678")"),
            ("8-BIT SR", s.registerString),
            ("PHASES", String(format: "%.2f,%.2f", s.phase1, s.phase2))
        ]
    }
}
