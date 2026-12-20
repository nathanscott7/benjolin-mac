import SwiftUI

struct ContentView: View {
    @ObservedObject var store: BenjolinStore
    @ObservedObject var audio: AudioEngineManager
    @ObservedObject var midi: AlesisVI49Controller

    var body: some View {
        ZStack(alignment: .bottom) {
            StorybookMeadowBackground()

            ScrollView {
                VStack(spacing: 18) {
                    synthChassis
                    MidiDeckView(store: store, audio: audio, midi: midi)
                    PresetVaultView(store: store, audio: audio)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
                .frame(maxWidth: 1120)
                .frame(maxWidth: .infinity)
            }

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundColor(StorybookTheme.cream)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(StorybookTheme.ink)
                            .overlay(Capsule().strokeBorder(StorybookTheme.yellowBtn, lineWidth: 2.8))
                    )
                    .shadow(color: StorybookTheme.ink.opacity(0.35), radius: 10, y: 4)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: store.toastMessage)
    }

    // MARK: - Main Seafoam Synth Chassis

    private var synthChassis: some View {
        VStack(spacing: 12) {
            // Top Bar: Brand, Live Scope, Power & Chaos
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(StorybookTheme.yellowBtn)
                                .frame(width: 28, height: 28)
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.6))
                            Path { p in
                                p.move(to: CGPoint(x: 6, y: 17))
                                p.addLine(to: CGPoint(x: 10, y: 9))
                                p.addLine(to: CGPoint(x: 14, y: 19))
                                p.addLine(to: CGPoint(x: 18, y: 8))
                                p.addLine(to: CGPoint(x: 22, y: 16))
                            }
                            .stroke(StorybookTheme.ink, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                            .frame(width: 28, height: 28)
                        }

                        Text("BENJOLIN")
                            .font(.system(size: 27, weight: .black, design: .rounded))
                            .foregroundColor(StorybookTheme.cream)
                            .shadow(color: StorybookTheme.ink, radius: 0, x: 2.5, y: 2.5)
                    }

                    Text("ROB HORDIJK EXACT EMULATION • NATIVE MACOS")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(Color(hex: 0x164843))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(StorybookTheme.cream.opacity(0.85))
                                .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
                        )
                        .lineLimit(1)
                }

                ScopeView(store: store, audio: audio)
                    .frame(minWidth: 280, maxWidth: .infinity)

                HStack(spacing: 8) {
                    Button {
                        audio.togglePower()
                    } label: {
                        HStack(spacing: 6) {
                            Text("●")
                            Text(audio.isRunning ? "SOUND ON" : "POWER ON")
                        }
                        .frame(minWidth: 96)
                    }
                    .buttonStyle(ChunkyButtonStyle(
                        fill: audio.isRunning ? StorybookTheme.emeraldBtn : StorybookTheme.coralBtn,
                        foreground: audio.isRunning ? StorybookTheme.ink : .white
                    ))

                    Button("✦ MUTATE") { store.mutate() }
                        .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.yellowBtn))

                    Button("⚄ CHAOS") { store.randomizeChaos() }
                        .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.lilacBtn))
                }
            }
            .padding(.horizontal, 6)

            // Cream Inner Faceplate
            VStack(spacing: 12) {
                // Signal Flow Ribbon
                HStack(spacing: 6) {
                    flowChip("OSC 1 (DATA)", StorybookTheme.osc1Knob)
                    Text("+").fontWeight(.black)
                    flowChip("OSC 2 (CLK)", StorybookTheme.osc2Knob)
                    Text("→").fontWeight(.black)
                    flowChip("8-BIT XOR RUNGLER → 3-BIT DAC", StorybookTheme.runglerKnob)
                    Text("↻").fontWeight(.black)
                    flowChip("PWM → 2-POLE ZDF SVF", StorybookTheme.filterKnob)

                    Spacer()

                    Text(audio.isRunning ? "COREAUDIO • \(Int(audio.sampleRate / 1000))kHz ×2 OS" : "DSP STANDBY • 2× OVERSAMPLED")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: 0x215950))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(Color(hex: 0xC9FAEA))
                                .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
                        )
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(hex: 0xFFF2CF))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
                )

                // 4 Core Hardware Modules
                HStack(alignment: .top, spacing: 11) {
                    osc1Module.frame(maxWidth: .infinity)
                    RunglerPanelView(store: store, audio: audio, midi: midi).frame(minWidth: 270, maxWidth: .infinity)
                    osc2Module.frame(maxWidth: .infinity)
                    filterModule.frame(minWidth: 275, maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)

                // Master Output Strip
                HStack(spacing: 12) {
                    Text("MASTER VOL")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .lineLimit(1)

                    Slider(
                        value: Binding(
                            get: { store.params.volume },
                            set: { v in store.setParams { $0.volume = v } }
                        ),
                        in: 0...1
                    )
                    .frame(width: 170)
                    .tint(StorybookTheme.ink)

                    Text("\(Int((store.params.volume * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(.white)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(StorybookTheme.ink.opacity(0.4), lineWidth: 1.5))
                        )

                    // VU Level Meter
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(hex: 0x1B3834))
                            Capsule()
                                .fill(LinearGradient(colors: [StorybookTheme.mintLed, StorybookTheme.yellowBtn, StorybookTheme.coralBtn], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * CGFloat(min(1.0, Double(audio.telemetry.peak) * 1.35)))
                        }
                        .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 2))
                    }
                    .frame(width: 105, height: 12)

                    Spacer()

                    Button(store.compareActive ? "A / [B] SAVED" : "[A] LIVE / B") {
                        store.toggleCompareAB()
                    }
                    .buttonStyle(ChunkyButtonStyle(fill: store.compareActive ? StorybookTheme.yellowBtn : StorybookTheme.cream, compact: true))

                    Button("↺ RESEED") { store.reseedCurrent() }
                        .buttonStyle(ChunkyButtonStyle(fill: StorybookTheme.cream, compact: true))

                    Text("Drag knobs vertically • Shift = Fine • Double-click = Reset")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(StorybookTheme.inkSoft)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color(hex: 0xE8F9F4))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
                )
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(StorybookTheme.cream)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 3.2))
            )
        }
        .padding(16)
        .celCard(fill: StorybookTheme.chassis, radius: 28, stroke: 3.5, shadow: 8)
        .overlay(rivetsOverlay)
    }

    // MARK: - Individual Synth Modules

    private var osc1Module: some View {
        VStack(spacing: 10) {
            moduleHeader("OSC 1", tag: "DATA / TRI-PUL")

            HStack(spacing: 8) {
                makeKnob("FREQ", key: "osc1Freq", def: 0.615, color: StorybookTheme.osc1Knob, fmt: .freq,
                         get: { store.params.osc1Freq }, set: { v in store.setParams { $0.osc1Freq = v } })
                makeKnob("RUNGLER", key: "osc1Rungler", def: 0.36, color: Color(hex: 0xFF9EC0), fmt: .percent,
                         get: { store.params.osc1Rungler }, set: { v in store.setParams { $0.osc1Rungler = v } })
            }

            Spacer(minLength: 10)

            makeKnob("X-FM (O2↔O1)", key: "crossFm", def: 0.0, color: Color(hex: 0xF7C948), fmt: .percent, size: 58,
                     get: { store.params.crossFm }, set: { v in store.setParams { $0.crossFm = v } })
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .celCard(fill: StorybookTheme.osc1Bg, radius: 18, stroke: 3, shadow: 5)
    }

    private var osc2Module: some View {
        VStack(spacing: 10) {
            moduleHeader("OSC 2", tag: "CLOCK / SWEEP")

            HStack(spacing: 8) {
                makeKnob("FREQ", key: "osc2Freq", def: 0.355, color: StorybookTheme.osc2Knob, fmt: .freq,
                         get: { store.params.osc2Freq }, set: { v in store.setParams { $0.osc2Freq = v } })
                makeKnob("RUNGLER", key: "osc2Rungler", def: 0.24, color: Color(hex: 0xFF9EC0), fmt: .percent,
                         get: { store.params.osc2Rungler }, set: { v in store.setParams { $0.osc2Rungler = v } })
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("CLK EDGE")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(StorybookTheme.inkSoft)
                    CartoonSegmentedPicker(
                        options: [(0, "1×"), (1, "2×")],
                        selection: Binding(
                            get: { store.params.clockRate },
                            set: { v in store.setParams({ $0.clockRate = v }, snap: true) }
                        ),
                        activeFill: Color(hex: 0x8CE0FF)
                    )
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("RUN POL")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(StorybookTheme.inkSoft)
                    CartoonSegmentedPicker(
                        options: [(0, "+CV"), (1, "-CV")],
                        selection: Binding(
                            get: { store.params.runglerInvert },
                            set: { v in store.setParams({ $0.runglerInvert = v }, snap: true) }
                        ),
                        activeFill: Color(hex: 0x8CE0FF)
                    )
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .celCard(fill: StorybookTheme.osc2Bg, radius: 18, stroke: 3, shadow: 5)
    }

    private var filterModule: some View {
        VStack(spacing: 9) {
            moduleHeader("FILTER", tag: "12dB ZDF SVF")

            HStack(spacing: 8) {
                makeKnob("CUTOFF", key: "filtCutoff", def: 0.51, color: StorybookTheme.filterKnob, fmt: .cutoff, size: 64,
                         get: { store.params.filtCutoff }, set: { v in store.setParams { $0.filtCutoff = v } })
                makeKnob("RESONANCE", key: "filtRes", def: 0.72, color: Color(hex: 0xFF7F6B), fmt: .percent, size: 64,
                         get: { store.params.filtRes }, set: { v in store.setParams { $0.filtRes = v } })
            }

            HStack(spacing: 8) {
                makeKnob("RUNGLER", key: "filtRungler", def: 0.52, color: Color(hex: 0xFF9EC0), fmt: .percent, size: 56,
                         get: { store.params.filtRungler }, set: { v in store.setParams { $0.filtRungler = v } })
                makeKnob("SWEEP (O2)", key: "filtSweep", def: 0.16, color: StorybookTheme.osc2Knob, fmt: .percent, size: 56,
                         get: { store.params.filtSweep }, set: { v in store.setParams { $0.filtSweep = v } })
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("RESPONSE MODE")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.inkSoft)
                CartoonSegmentedPicker(
                    options: [(0, "LP"), (1, "BP"), (2, "HP")],
                    selection: Binding(
                        get: { store.params.filtMode },
                        set: { v in store.setParams({ $0.filtMode = v }, snap: true) }
                    ),
                    activeFill: Color(hex: 0xFFB46E)
                )
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("FILTER INPUT")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(StorybookTheme.inkSoft)
                CartoonSegmentedPicker(
                    options: [(0, "PWM"), (1, "XOR"), (2, "MIX"), (3, "TRI"), (4, "SINE")],
                    selection: Binding(
                        get: { store.params.filtSource },
                        set: { v in store.setParams({ $0.filtSource = v }, snap: true) }
                    ),
                    activeFill: Color(hex: 0xFFB46E)
                )
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .celCard(fill: StorybookTheme.filterBg, radius: 18, stroke: 3, shadow: 5)
    }

    // MARK: - Helpers

    private func makeKnob(
        _ label: String,
        key: String,
        def: Double,
        color: Color,
        fmt: KnobFormat,
        size: CGFloat = 68,
        get: @escaping () -> Double,
        set: @escaping (Double) -> Void
    ) -> some View {
        let badge = midi.ccBadge(for: key)
        return CartoonKnob(
            label: label,
            value: Binding(get: get, set: set),
            defaultValue: def,
            color: color,
            format: fmt,
            size: size,
            midiBadge: badge?.text,
            isMidiFlashed: badge != nil && midi.flashedKnobSlot == badge?.slot,
            isLearnTarget: badge != nil && midi.learnTarget == .knob(slot: badge!.slot),
            isLearnMode: midi.learnMode,
            onSelectLearn: { if let slot = badge?.slot { midi.selectLearnTarget(.knob(slot: slot)) } }
        )
    }

    private func moduleHeader(_ title: String, tag: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .black, design: .rounded))
            Spacer()
            Text(tag)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(StorybookTheme.cream).overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.8)))
        }
        .padding(.bottom, 4)
        .overlay(alignment: .bottom) {
            Rectangle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                .foregroundColor(StorybookTheme.ink.opacity(0.25))
                .frame(height: 1)
        }
    }

    private func flowChip(_ title: String, _ fill: Color) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .black, design: .rounded))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
            )
    }

    private var rivetsOverlay: some View {
        VStack {
            HStack { rivet; Spacer(); rivet }
            Spacer()
            HStack { rivet; Spacer(); rivet }
        }
        .padding(9)
        .allowsHitTesting(false)
    }

    private var rivet: some View {
        Circle()
            .fill(Color(hex: 0xFFE07A))
            .frame(width: 11, height: 11)
            .overlay(Circle().strokeBorder(StorybookTheme.ink, lineWidth: 2))
    }
}
