import SwiftUI

/// Retro mint-phosphor oscilloscope & XY Chaos Attractor display.
struct ScopeView: View {
    @ObservedObject var store: BenjolinStore
    @ObservedObject var audio: AudioEngineManager

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(audio.isRunning ? StorybookTheme.mintLed : StorybookTheme.coralBtn)
                        .frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(StorybookTheme.ink, lineWidth: 1.4))
                        .shadow(color: audio.isRunning ? StorybookTheme.mintLed : .clear, radius: 4)

                    Text(store.scopeMode == .wave ? "SCOPE • RUNGLER CV" : "XY CHAOS ATTRACTOR")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: 0xA7F3DB))
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(BenjolinStore.ScopeMode.allCases, id: \.self) { mode in
                        Button {
                            store.scopeMode = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .foregroundColor(StorybookTheme.ink)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(store.scopeMode == mode ? StorybookTheme.yellowBtn : StorybookTheme.cream)
                                        .overlay(Capsule().strokeBorder(StorybookTheme.ink, lineWidth: 1.8))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Canvas { ctx, sz in
                let w = sz.width
                let h = sz.height

                // Phosphor background
                ctx.fill(Path(CGRect(origin: .zero, size: sz)), with: .color(StorybookTheme.screenBg))

                // Subtle CRT grid
                var grid = Path()
                for i in 1..<8 {
                    let x = w * CGFloat(i) / 8.0
                    grid.move(to: CGPoint(x: x, y: 0))
                    grid.addLine(to: CGPoint(x: x, y: h))
                }
                for j in 1..<4 {
                    let y = h * CGFloat(j) / 4.0
                    grid.move(to: CGPoint(x: 0, y: y))
                    grid.addLine(to: CGPoint(x: w, y: y))
                }
                ctx.stroke(grid, with: .color(Color(hex: 0x7CFFCB, alpha: 0.14)), lineWidth: 1)

                if !audio.isRunning {
                    // Idle standby sine line
                    var idle = Path()
                    for i in 0..<80 {
                        let t = Double(i) / 79.0
                        let x = CGFloat(t) * w
                        let y = h * 0.5 + CGFloat(sin(t * .pi * 6.0) * sin(t * .pi) * 10.0)
                        if i == 0 { idle.move(to: CGPoint(x: x, y: y)) }
                        else { idle.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    ctx.stroke(idle, with: .color(Color(hex: 0x7CFFCB, alpha: 0.45)), lineWidth: 2)
                    ctx.draw(
                        Text("PRESS POWER ON TO WAKE THE RUNGLER")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: 0x89EAD0)),
                        at: CGPoint(x: w * 0.5, y: h * 0.5)
                    )
                } else if store.scopeMode == .wave {
                    let wave = audio.telemetry.wave
                    let rung = audio.telemetry.rungler
                    let count = min(wave.count, rung.count)
                    guard count > 1 else { return }

                    // Stepped Rungler CV trace (bubblegum pink)
                    var rPath = Path()
                    for i in 0..<count {
                        let x = w * CGFloat(i) / CGFloat(count - 1)
                        let y = h * 0.5 - CGFloat(rung[i]) * (h * 0.36)
                        if i == 0 { rPath.move(to: CGPoint(x: x, y: y)) }
                        else { rPath.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    ctx.stroke(rPath, with: .color(Color(hex: 0xFF8AB4, alpha: 0.85)), lineWidth: 2)

                    // Audio output waveform (glowing mint)
                    var wPath = Path()
                    for i in 0..<count {
                        let x = w * CGFloat(i) / CGFloat(count - 1)
                        let y = h * 0.5 - CGFloat(wave[i]) * (h * 0.44)
                        if i == 0 { wPath.move(to: CGPoint(x: x, y: y)) }
                        else { wPath.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    ctx.stroke(wPath, with: .color(Color(hex: 0x7CFFCB)), lineWidth: 2.3)
                } else {
                    // XY Chaos Attractor (OSC 1 Tri vs Filter Output)
                    let wave = audio.telemetry.wave
                    let tri1 = audio.telemetry.tri1
                    let count = min(wave.count, tri1.count)
                    guard count > 1 else { return }

                    var xy = Path()
                    for i in 0..<count {
                        let x = w * 0.5 + CGFloat(tri1[i]) * (w * 0.38)
                        let y = h * 0.5 - CGFloat(wave[i]) * (h * 0.42)
                        if i == 0 { xy.move(to: CGPoint(x: x, y: y)) }
                        else { xy.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    ctx.stroke(xy, with: .color(Color(hex: 0xFFE066)), lineWidth: 2.1)
                }
            }
            .frame(height: 78)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(StorybookTheme.ink, lineWidth: 2.4)
            )
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(StorybookTheme.screenBezel)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(StorybookTheme.ink, lineWidth: 2.8)
                )
        )
    }
}
