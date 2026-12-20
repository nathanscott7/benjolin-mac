import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum StorybookTheme {
    static let ink = Color(hex: 0x252338)
    static let inkSoft = Color(hex: 0x43405E)
    static let cream = Color(hex: 0xFFF8E7)
    static let creamDeep = Color(hex: 0xF5EACF)
    static let chassis = Color(hex: 0x59C4B6)
    static let chassisHi = Color(hex: 0x88E0D4)
    static let chassisDark = Color(hex: 0x3EA699)

    static let osc1Bg = Color(hex: 0xFFF0B3)
    static let osc1Knob = Color(hex: 0xFFD84D)
    static let osc2Bg = Color(hex: 0xD5F1FF)
    static let osc2Knob = Color(hex: 0x7BD3FF)
    static let runglerBg = Color(hex: 0xFFD8E8)
    static let runglerKnob = Color(hex: 0xFF8AB4)
    static let filterBg = Color(hex: 0xFFE0C2)
    static let filterKnob = Color(hex: 0xFFA559)

    static let midiDeckBg = Color(hex: 0xE8F6FF)
    static let mintLed = Color(hex: 0x5CF2B8)
    static let emeraldBtn = Color(hex: 0x4FD180)
    static let coralBtn = Color(hex: 0xFF6B7A)
    static let lilacBtn = Color(hex: 0xC49BFF)
    static let yellowBtn = Color(hex: 0xFFD84D)
    static let screenBg = Color(hex: 0x173330)
    static let screenBezel = Color(hex: 0x2E4E4B)
}

/// Cel-shaded cartoon container with thick ink stroke and solid offset drop shadow.
struct CelCardModifier: ViewModifier {
    var fill: Color
    var radius: CGFloat = 18
    var strokeWidth: CGFloat = 3
    var shadowOffset: CGFloat = 5

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(StorybookTheme.ink)
                        .offset(x: 0, y: shadowOffset)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(fill)
                        .overlay(
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .strokeBorder(StorybookTheme.ink, lineWidth: strokeWidth)
                        )
                }
            )
    }
}

extension View {
    func celCard(fill: Color, radius: CGFloat = 18, stroke: CGFloat = 3, shadow: CGFloat = 5) -> some View {
        modifier(CelCardModifier(fill: fill, radius: radius, strokeWidth: stroke, shadowOffset: shadow))
    }
}

/// Chunky cartoon tactile button with offset cel shadow press physics.
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = StorybookTheme.cream
    var foreground: Color = StorybookTheme.ink
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let pressY: CGFloat = configuration.isPressed ? (compact ? 2.5 : 3.5) : 0
        let shadowY: CGFloat = compact ? 3 : 4

        return configuration.label
            .font(.system(size: compact ? 11.5 : 13, weight: .heavy, design: .rounded))
            .foregroundColor(foreground)
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 5 : 8)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                        .fill(StorybookTheme.ink)
                        .offset(y: shadowY)
                    RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                        .fill(fill)
                        .overlay(
                            RoundedRectangle(cornerRadius: compact ? 10 : 13, style: .continuous)
                                .strokeBorder(StorybookTheme.ink, lineWidth: compact ? 2.3 : 2.8)
                        )
                        .offset(y: pressY)
                }
            )
            .offset(y: 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Cartoon segmented pill selector matching the web prototype's module switches.
struct CartoonSegmentedPicker<T: Hashable>: View {
    let options: [(value: T, label: String)]
    @Binding var selection: T
    var activeFill: Color = StorybookTheme.yellowBtn

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let isSel = (selection == opt.value)
                Button {
                    selection = opt.value
                } label: {
                    Text(opt.label)
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundColor(isSel ? StorybookTheme.ink : StorybookTheme.inkSoft)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSel ? activeFill : Color.clear)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(isSel ? StorybookTheme.ink : Color.clear, lineWidth: 1.8)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(StorybookTheme.cream.opacity(0.9))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(StorybookTheme.ink, lineWidth: 2.3)
                )
        )
    }
}

/// Whimsical Adventure Time-influenced storybook landscape (zero copyrighted characters).
struct StorybookMeadowBackground: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height

            // Sky Gradient
            let skyRect = CGRect(origin: .zero, size: size)
            ctx.fill(
                Path(skyRect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(hex: 0x76D2FB),
                        Color(hex: 0xC6F2FF),
                        Color(hex: 0xECFFEF)
                    ]),
                    startPoint: CGPoint(x: w * 0.5, y: 0),
                    endPoint: CGPoint(x: w * 0.5, y: h * 0.85)
                )
            )

            // Fluffy Cartoon Clouds
            drawCloud(ctx: ctx, origin: CGPoint(x: w * 0.06, y: 42), scale: 1.0, fill: Color(hex: 0xFFFDF6))
            drawCloud(ctx: ctx, origin: CGPoint(x: w * 0.78, y: 30), scale: 0.92, fill: Color(hex: 0xFFFDF6))
            drawCloud(ctx: ctx, origin: CGPoint(x: w * 0.44, y: 18), scale: 0.72, fill: Color(hex: 0xFFF8EC))

            // Sparkle Stars
            drawSparkle(ctx: ctx, center: CGPoint(x: w * 0.24, y: 58), radius: 13)
            drawSparkle(ctx: ctx, center: CGPoint(x: w * 0.93, y: 130), radius: 11)

            // Distant Candy Crystal Mountains
            var pinkPeak = Path()
            pinkPeak.move(to: CGPoint(x: w * 0.05, y: h * 0.82))
            pinkPeak.addLine(to: CGPoint(x: w * 0.12, y: h * 0.58))
            pinkPeak.addLine(to: CGPoint(x: w * 0.19, y: h * 0.82))
            pinkPeak.closeSubpath()
            ctx.fill(pinkPeak, with: .color(Color(hex: 0xFFC4D8)))
            ctx.stroke(pinkPeak, with: .color(StorybookTheme.ink), lineWidth: 3)

            var icePeak = Path()
            icePeak.move(to: CGPoint(x: w * 0.80, y: h * 0.82))
            icePeak.addLine(to: CGPoint(x: w * 0.87, y: h * 0.52))
            icePeak.addLine(to: CGPoint(x: w * 0.94, y: h * 0.82))
            icePeak.closeSubpath()
            ctx.fill(icePeak, with: .color(Color(hex: 0xB5E5FF)))
            ctx.stroke(icePeak, with: .color(StorybookTheme.ink), lineWidth: 3)

            // Far Rolling Meadow Hill
            var farHill = Path()
            farHill.move(to: CGPoint(x: -10, y: h * 0.78))
            farHill.addQuadCurve(to: CGPoint(x: w * 0.52, y: h * 0.74), control: CGPoint(x: w * 0.25, y: h * 0.65))
            farHill.addQuadCurve(to: CGPoint(x: w + 10, y: h * 0.76), control: CGPoint(x: w * 0.78, y: h * 0.82))
            farHill.addLine(to: CGPoint(x: w + 10, y: h + 10))
            farHill.addLine(to: CGPoint(x: -10, y: h + 10))
            farHill.closeSubpath()
            ctx.fill(farHill, with: .color(Color(hex: 0x8DE098)))
            ctx.stroke(farHill, with: .color(StorybookTheme.ink), lineWidth: 3.5)

            // Near Rolling Meadow Hill
            var nearHill = Path()
            nearHill.move(to: CGPoint(x: -10, y: h * 0.87))
            nearHill.addQuadCurve(to: CGPoint(x: w * 0.55, y: h * 0.85), control: CGPoint(x: w * 0.28, y: h * 0.79))
            nearHill.addQuadCurve(to: CGPoint(x: w + 10, y: h * 0.84), control: CGPoint(x: w * 0.80, y: h * 0.90))
            nearHill.addLine(to: CGPoint(x: w + 10, y: h + 10))
            nearHill.addLine(to: CGPoint(x: -10, y: h + 10))
            nearHill.closeSubpath()
            ctx.fill(nearHill, with: .color(Color(hex: 0x5CC973)))
            ctx.stroke(nearHill, with: .color(StorybookTheme.ink), lineWidth: 3.5)

            // Lollipop Trees on edges
            drawLollipopTree(ctx: ctx, base: CGPoint(x: 46, y: h * 0.86), canopyColor: Color(hex: 0x52C98A))
            drawLollipopTree(ctx: ctx, base: CGPoint(x: w - 46, y: h * 0.85), canopyColor: Color(hex: 0xFF92B5))
        }
        .ignoresSafeArea()
    }

    private func drawCloud(ctx: GraphicsContext, origin: CGPoint, scale: CGFloat, fill: Color) {
        var p = Path()
        let x = origin.x
        let y = origin.y
        let s = scale
        p.addRoundedRect(in: CGRect(x: x, y: y + 18 * s, width: 112 * s, height: 30 * s), cornerSize: CGSize(width: 15 * s, height: 15 * s))
        p.addEllipse(in: CGRect(x: x + 16 * s, y: y + 4 * s, width: 38 * s, height: 36 * s))
        p.addEllipse(in: CGRect(x: x + 44 * s, y: y - 4 * s, width: 44 * s, height: 42 * s))
        ctx.fill(p, with: .color(fill))
        ctx.stroke(p, with: .color(StorybookTheme.ink), lineWidth: 2.8)
    }

    private func drawSparkle(ctx: GraphicsContext, center: CGPoint, radius: CGFloat) {
        var p = Path()
        let inner = radius * 0.34
        for i in 0..<8 {
            let angle = Double(i) * .pi / 4.0
            let r = (i % 2 == 0) ? radius : inner
            let pt = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.fill(p, with: .color(Color(hex: 0xFFE66D)))
        ctx.stroke(p, with: .color(StorybookTheme.ink), lineWidth: 2.2)
    }

    private func drawLollipopTree(ctx: GraphicsContext, base: CGPoint, canopyColor: Color) {
        var trunk = Path()
        trunk.move(to: base)
        trunk.addLine(to: CGPoint(x: base.x, y: base.y - 54))
        ctx.stroke(trunk, with: .color(StorybookTheme.ink), style: StrokeStyle(lineWidth: 5, lineCap: .round))

        let circle = Path(ellipseIn: CGRect(x: base.x - 22, y: base.y - 84, width: 44, height: 44))
        ctx.fill(circle, with: .color(canopyColor))
        ctx.stroke(circle, with: .color(StorybookTheme.ink), lineWidth: 2.8)
    }
}
