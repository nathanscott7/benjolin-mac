import SwiftUI

/// Interactive 8-bit Rungler Shift Register + 3-Bit DAC + Loop/Chaos Comparator module.
struct RunglerPanelView: View {
    @ObservedObject var store: BenjolinStore
    @ObservedObject var audio: AudioEngineManager
    @ObservedObject var midi: AlesisVI49Controller

    private var activeTapIndices: Set<Int> {
        store.params.dacTaps == 0 ? [5, 6, 7] : [1, 3, 6]
    }

    var body: some View {
        VStack(spacing: 10) {
            // Module Header
            HStack {
                Text("RUNGLER")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                Spacer()
                Text("CD4021 • 3-BIT DAC")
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

            // 8 Interactive Clickable Shift Register Beads + DAC Staircase
            VStack(spacing: 6) {
                HStack {
                    Text("SHIFT REG (CLICK BITS)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                    Spacer()
                    Text("STEP \(audio.telemetry.dacStep)/7")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }

                HStack(spacing: 4) {
                    ForEach(0..<8, id: \.self) { idx in
                        let isOn = idx < audio.telemetry.reg.count && audio.telemetry.reg[idx] != 0
                        let isTap = activeTapIndices.contains(idx)
                        Button {
                            store.toggleShiftRegisterBit(idx)
                        } label: {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(isOn ? (isTap ? StorybookTheme.ink : .white) : StorybookTheme.ink.opacity(0.55))
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background(
                                    Circle()
                                        .fill(isOn ? (isTap ? Color(hex: 0xFFD449) : Color(hex: 0xFF5C93)) : Color(hex: 0xE7DCE2))
                                        .overlay(Circle().strokeBorder(StorybookTheme.ink, lineWidth: 2.2))
                                        .overlay(
                                            Circle()
                                                .strokeBorder(isTap ? Color(hex: 0xF4B926) : .clear, lineWidth: 2)
                                                .padding(-2)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Toggle Shift Register Bit \(idx + 1)")
                    }
                }

                // 8-Step 3-Bit DAC Staircase Meter
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<8, id: \.self) { step in
                        let cur = audio.telemetry.dacStep
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(step == cur ? Color(hex: 0xFFD449) : (step < cur ? Color(hex: 0xFF6FA3) : StorybookTheme.ink.opacity(0.14)))
                            .overlay(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .strokeBorder(StorybookTheme.ink, lineWidth: 1.4)
                            )
                            .frame(height: CGFloat(6 + Double(step) / 7.0 * 14.0))
                    }
                }
                .frame(height: 22, alignment: .bottom)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(StorybookTheme.cream.opacity(0.9))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(StorybookTheme.ink, lineWidth: 2.3))
            )

            // Loop / Chaos Bipolar Comparator Knob
            let badge = midi.ccBadge(for: "loopThreshold")
            CartoonKnob(
                label: "LOOP / CHAOS",
                value: Binding(
                    get: { store.params.loopThreshold },
                    set: { val in store.setParams { $0.loopThreshold = val } }
                ),
                defaultValue: 0.0,
                color: StorybookTheme.runglerKnob,
                format: .loop,
                range: -1.0...1.0,
                bipolar: true,
                size: 58,
                midiBadge: badge?.text,
                isMidiFlashed: badge != nil && midi.flashedKnobSlot == badge?.slot,
                isLearnTarget: badge != nil && midi.learnTarget == .knob(slot: badge!.slot),
                isLearnMode: midi.learnMode,
                onSelectLearn: { if let slot = badge?.slot { midi.selectLearnTarget(.knob(slot: slot)) } }
            )

            // Instant 8-LOOP / CHAOS / 16-LOOP Snap
            CartoonSegmentedPicker(
                options: [(-1, "8-LOOP"), (0, "CHAOS"), (1, "16-LOOP")],
                selection: Binding(
                    get: {
                        if store.params.loopThreshold <= -0.96 { return -1 }
                        if store.params.loopThreshold >= 0.96 { return 1 }
                        return 0
                    },
                    set: { snapVal in
                        store.setParams({ $0.loopThreshold = Double(snapVal) }, snap: true)
                    }
                ),
                activeFill: Color(hex: 0xFF9EC0)
            )

            // Steps & DAC Taps
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("STEPS")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(StorybookTheme.inkSoft)
                    CartoonSegmentedPicker(
                        options: [(0, "8/16"), (1, "127")],
                        selection: Binding(
                            get: { store.params.stepsMode },
                            set: { v in store.setParams({ $0.stepsMode = v }, snap: true) }
                        ),
                        activeFill: Color(hex: 0xFF9EC0)
                    )
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("DAC TAPS")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(StorybookTheme.inkSoft)
                    CartoonSegmentedPicker(
                        options: [(0, "6·7·8"), (1, "2·4·7")],
                        selection: Binding(
                            get: { store.params.dacTaps },
                            set: { v in store.setParams({ $0.dacTaps = v }, snap: true) }
                        ),
                        activeFill: Color(hex: 0xFF9EC0)
                    )
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .celCard(fill: StorybookTheme.runglerBg, radius: 18, stroke: 3, shadow: 5)
    }
}
