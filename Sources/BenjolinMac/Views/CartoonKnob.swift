import AppKit
import SwiftUI

enum KnobFormat {
    case freq
    case cutoff
    case percent
    case loop

    func format(_ value: Double) -> String {
        switch self {
        case .freq:
            let hz = BenjolinDSP.oscFreqHz(value)
            if hz < 1 { return String(format: "%.2f Hz", hz) }
            if hz < 100 { return String(format: "%.1f Hz", hz) }
            if hz < 1000 { return "\(Int(hz.rounded())) Hz" }
            return String(format: "%.2f kHz", hz / 1000.0)
        case .cutoff:
            let hz = BenjolinDSP.filterCutoffHz(value)
            if hz < 1000 { return "\(Int(hz.rounded())) Hz" }
            return String(format: "%.2f kHz", hz / 1000.0)
        case .percent:
            return "\(Int((value * 100.0).rounded()))%"
        case .loop:
            if value <= -0.96 { return "8-LOOP" }
            if value >= 0.96 { return "16-LOOP" }
            if abs(value) < 0.04 { return "CHAOS 0.00" }
            return String(format: "%+.2f", value)
        }
    }
}

/// Custom cel-shaded rotary synth knob with vertical drag, Shift fine control,
/// double-click reset, live value arc, and Alesis VI49 CC badge / MIDI Learn target.
struct CartoonKnob: View {
    let label: String
    @Binding var value: Double
    let defaultValue: Double
    let color: Color
    let format: KnobFormat
    var range: ClosedRange<Double> = 0.0...1.0
    var bipolar: Bool = false
    var size: CGFloat = 68
    var midiBadge: String? = nil
    var isMidiFlashed: Bool = false
    var isLearnTarget: Bool = false
    var isLearnMode: Bool = false
    var onSelectLearn: (() -> Void)? = nil
    var onChange: ((Double) -> Void)? = nil

    @State private var dragStartValue: Double? = nil

    private var normalized: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(1.0, max(0.0, (value - range.lowerBound) / span))
    }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Canvas { ctx, sz in
                    let cx = sz.width * 0.5
                    let cy = sz.height * 0.5
                    let center = CGPoint(x: cx, y: cy)
                    let arcR = min(sz.width, sz.height) * 0.43
                    let capR = min(sz.width, sz.height) * 0.32

                    // Angles in Canvas coordinates (0° = right, 90° = down):
                    // -135° from top = 135° in Canvas; +135° from top = 405° (45°)
                    let startDeg = 135.0
                    let endDeg = 405.0
                    let curDeg = startDeg + normalized * 270.0

                    // Track background arc
                    var bgArc = Path()
                    bgArc.addArc(center: center, radius: arcR, startAngle: .degrees(startDeg), endAngle: .degrees(endDeg), clockwise: false)
                    ctx.stroke(bgArc, with: .color(StorybookTheme.ink.opacity(0.18)), style: StrokeStyle(lineWidth: 5, lineCap: .round))

                    // Active value arc
                    var valArc = Path()
                    if bipolar {
                        let midDeg = 270.0
                        let a0 = min(midDeg, curDeg)
                        let a1 = max(midDeg, curDeg)
                        if a1 - a0 > 0.5 {
                            valArc.addArc(center: center, radius: arcR, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
                        }
                    } else if curDeg - startDeg > 0.5 {
                        valArc.addArc(center: center, radius: arcR, startAngle: .degrees(startDeg), endAngle: .degrees(curDeg), clockwise: false)
                    }
                    ctx.stroke(valArc, with: .color(StorybookTheme.ink), style: StrokeStyle(lineWidth: 5, lineCap: .round))

                    // Hard cel-shaded offset shadow
                    let shadowRect = CGRect(x: cx - capR + 2, y: cy - capR + 3.5, width: capR * 2, height: capR * 2)
                    ctx.fill(Path(ellipseIn: shadowRect), with: .color(StorybookTheme.ink))

                    // Knob cap
                    let capRect = CGRect(x: cx - capR, y: cy - capR, width: capR * 2, height: capR * 2)
                    let capPath = Path(ellipseIn: capRect)
                    ctx.fill(capPath, with: .color(color))
                    ctx.stroke(capPath, with: .color(StorybookTheme.ink), lineWidth: 3)

                    // Glossy cartoon specular crescent
                    var shine = Path()
                    shine.addArc(center: center, radius: capR * 0.72, startAngle: .degrees(205), endAngle: .degrees(275), clockwise: false)
                    ctx.stroke(shine, with: .color(.white.opacity(0.72)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

                    // Pointer needle
                    let rad = curDeg * .pi / 180.0
                    let tip = CGPoint(x: cx + CGFloat(cos(rad)) * (capR * 0.80), y: cy + CGFloat(sin(rad)) * (capR * 0.80))
                    var needle = Path()
                    needle.move(to: center)
                    needle.addLine(to: tip)
                    ctx.stroke(needle, with: .color(StorybookTheme.ink), style: StrokeStyle(lineWidth: 3.8, lineCap: .round))

                    // Cream center cap dot
                    let dotR: CGFloat = 4.2
                    let dotRect = CGRect(x: cx - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2)
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(StorybookTheme.cream))
                    ctx.stroke(Path(ellipseIn: dotRect), with: .color(StorybookTheme.ink), lineWidth: 2)
                }
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 3, dash: [5, 4]))
                        .foregroundColor(isLearnTarget ? Color(hex: 0xFF5C93) : .clear)
                        .padding(-3)
                )
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if isLearnMode {
                            if dragStartValue == nil {
                                dragStartValue = value
                                onSelectLearn?()
                            }
                            return
                        }
                        if dragStartValue == nil { dragStartValue = value }
                        guard let start = dragStartValue else { return }
                        let shiftHeld = NSEvent.modifierFlags.contains(.shift)
                        let sensitivity: Double = shiftHeld ? 720.0 : 165.0
                        let delta = (-Double(gesture.translation.height) / sensitivity) * (range.upperBound - range.lowerBound)
                        let next = min(range.upperBound, max(range.lowerBound, start + delta))
                        value = next
                        onChange?(next)
                    }
                    .onEnded { _ in
                        dragStartValue = nil
                    }
            )
            .onTapGesture(count: 2) {
                guard !isLearnMode else { return }
                value = defaultValue
                onChange?(defaultValue)
            }

            Text(label)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(StorybookTheme.ink)
                .lineLimit(1)

            Text(format.format(value))
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(StorybookTheme.inkSoft)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.78))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(StorybookTheme.ink.opacity(0.35), lineWidth: 1.4)
                        )
                )

            if let badge = midiBadge {
                Text(badge)
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .foregroundColor(StorybookTheme.ink)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill(isLearnTarget ? Color(hex: 0xFF9EC0) : (isMidiFlashed ? StorybookTheme.mintLed : StorybookTheme.midiDeckBg))
                            .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.6))
                    )
                    .scaleEffect(isMidiFlashed ? 1.1 : 1.0)
                    .animation(.easeOut(duration: 0.12), value: isMidiFlashed)
                    .onTapGesture {
                        onSelectLearn?()
                    }
            }
        }
        .frame(minWidth: 74)
    }
}
