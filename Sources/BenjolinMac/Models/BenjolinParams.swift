import Foundation

/// All continuous and discrete parameters of the Rob Hordijk Benjolin emulation.
struct BenjolinParams: Codable, Equatable, Sendable {
    var osc1Freq: Double = 0.615
    var osc1Rungler: Double = 0.36
    var osc2Freq: Double = 0.355
    var osc2Rungler: Double = 0.24
    var crossFm: Double = 0.0
    var filtCutoff: Double = 0.51
    var filtRes: Double = 0.72
    var filtRungler: Double = 0.52
    var filtSweep: Double = 0.16
    var loopThreshold: Double = 0.0
    var stepsMode: Int = 0        // 0 = 8/16 (bit 8), 1 = 127 LFSR (bit6 ^ bit7)
    var clockRate: Int = 0        // 0 = 1x rising edge, 1 = 2x both edges
    var dacTaps: Int = 0          // 0 = bits 6,7,8 (Hordijk), 1 = bits 2,4,7
    var runglerInvert: Int = 0    // 0 = +CV, 1 = -CV
    var filtMode: Int = 0         // 0 = LP, 1 = BP, 2 = HP
    var filtSource: Int = 0       // 0 = PWM, 1 = XOR, 2 = MIX, 3 = TRI, 4 = BP-SINE
    var volume: Double = 0.65
    var pitchBend: Double = 0.0   // -1..+1 (±1 octave bend on OSC 1)

    static let defaultInit = BenjolinParams()
}

/// Exact internal circuit state captured for deterministic chaotic preset recall.
struct BenjolinSeedState: Codable, Equatable, Sendable {
    var reg: [Int]                // 8 bits (0 or 1)
    var phase1: Double
    var phase2: Double
    var prevPul2: Int

    init(reg: [Int] = [1, 0, 1, 1, 0, 0, 1, 0], phase1: Double = 0.12, phase2: Double = 0.37, prevPul2: Int = 0) {
        if reg.count == 8 {
            self.reg = reg.map { $0 != 0 ? 1 : 0 }
        } else {
            self.reg = [1, 0, 1, 1, 0, 0, 1, 0]
        }
        self.phase1 = phase1
        self.phase2 = phase2
        self.prevPul2 = prevPul2 != 0 ? 1 : 0
    }

    var registerString: String {
        reg.map { $0 != 0 ? "1" : "0" }.joined()
    }
}

/// Complete exact Benjolin preset (compatible with the web app's JSON schema).
struct ExactPreset: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var name: String
    var tag: String
    var factory: Bool
    var savedAt: String?
    var params: BenjolinParams
    var seedState: BenjolinSeedState

    var filterModeLabel: String {
        switch params.filtMode {
        case 1: return "BP"
        case 2: return "HP"
        default: return "LP"
        }
    }
}

enum BenjolinFactoryPresets {
    static let all: [ExactPreset] = [
        ExactPreset(
            id: "fac-meadow-rungler",
            name: "Meadow Rungler Groove",
            tag: "Classic Chaos",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.615, osc1Rungler: 0.36, osc2Freq: 0.355, osc2Rungler: 0.24,
                crossFm: 0.0, filtCutoff: 0.51, filtRes: 0.72, filtRungler: 0.52, filtSweep: 0.16,
                loopThreshold: 0.0, stepsMode: 0, clockRate: 0, dacTaps: 0, runglerInvert: 0,
                filtMode: 0, filtSource: 0, volume: 0.65
            ),
            seedState: BenjolinSeedState(reg: [1, 0, 1, 1, 0, 0, 1, 0], phase1: 0.12, phase2: 0.37, prevPul2: 0)
        ),
        ExactPreset(
            id: "fac-sugar-bells",
            name: "Sugar Crystal 8-Loop",
            tag: "Locked 8-Step",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.69, osc1Rungler: 0.42, osc2Freq: 0.39, osc2Rungler: 0.08,
                crossFm: 0.0, filtCutoff: 0.62, filtRes: 0.89, filtRungler: 0.64, filtSweep: 0.05,
                loopThreshold: -1.0, stepsMode: 0, clockRate: 0, dacTaps: 0, runglerInvert: 0,
                filtMode: 1, filtSource: 0, volume: 0.68
            ),
            seedState: BenjolinSeedState(reg: [1, 0, 0, 1, 1, 0, 1, 0], phase1: 0.0, phase2: 0.0, prevPul2: 0)
        ),
        ExactPreset(
            id: "fac-handheld-chiptune",
            name: "Pocket Arcade Chaos",
            tag: "16-Step XOR",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.72, osc1Rungler: 0.54, osc2Freq: 0.43, osc2Rungler: 0.18,
                crossFm: 0.04, filtCutoff: 0.74, filtRes: 0.52, filtRungler: 0.44, filtSweep: 0.12,
                loopThreshold: 1.0, stepsMode: 0, clockRate: 1, dacTaps: 1, runglerInvert: 0,
                filtMode: 0, filtSource: 1, volume: 0.62
            ),
            seedState: BenjolinSeedState(reg: [1, 1, 0, 1, 0, 0, 1, 1], phase1: 0.25, phase2: 0.11, prevPul2: 0)
        ),
        ExactPreset(
            id: "fac-lumpy-nebula",
            name: "Nebula Swamp Drone",
            tag: "Audio-Rate FM",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.46, osc1Rungler: 0.28, osc2Freq: 0.58, osc2Rungler: 0.34,
                crossFm: 0.28, filtCutoff: 0.42, filtRes: 0.82, filtRungler: 0.35, filtSweep: 0.58,
                loopThreshold: 0.12, stepsMode: 1, clockRate: 0, dacTaps: 0, runglerInvert: 0,
                filtMode: 0, filtSource: 0, volume: 0.65
            ),
            seedState: BenjolinSeedState(reg: [0, 1, 1, 0, 1, 0, 1, 1], phase1: 0.44, phase2: 0.82, prevPul2: 1)
        ),
        ExactPreset(
            id: "fac-frost-cavern",
            name: "Frost Cavern Pings",
            tag: "Resonant BP",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.28, osc1Rungler: 0.48, osc2Freq: 0.34, osc2Rungler: 0.41,
                crossFm: 0.0, filtCutoff: 0.58, filtRes: 0.94, filtRungler: 0.74, filtSweep: 0.26,
                loopThreshold: -0.18, stepsMode: 1, clockRate: 0, dacTaps: 1, runglerInvert: 1,
                filtMode: 1, filtSource: 2, volume: 0.70
            ),
            seedState: BenjolinSeedState(reg: [1, 0, 1, 0, 0, 1, 1, 0], phase1: 0.05, phase2: 0.51, prevPul2: 1)
        ),
        ExactPreset(
            id: "fac-cinder-acid",
            name: "Cinder Cavern Acid",
            tag: "Squishy LP",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.53, osc1Rungler: 0.26, osc2Freq: 0.41, osc2Rungler: 0.16,
                crossFm: 0.08, filtCutoff: 0.36, filtRes: 0.86, filtRungler: 0.62, filtSweep: 0.42,
                loopThreshold: -0.62, stepsMode: 0, clockRate: 0, dacTaps: 0, runglerInvert: 0,
                filtMode: 0, filtSource: 0, volume: 0.66
            ),
            seedState: BenjolinSeedState(reg: [1, 1, 0, 0, 1, 0, 1, 0], phase1: 0.33, phase2: 0.18, prevPul2: 0)
        ),
        ExactPreset(
            id: "fac-sine-oracle",
            name: "Hordijk Sine Oracle",
            tag: "BP Feedback",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.48, osc1Rungler: 0.22, osc2Freq: 0.37, osc2Rungler: 0.30,
                crossFm: 0.0, filtCutoff: 0.55, filtRes: 0.76, filtRungler: 0.48, filtSweep: 0.22,
                loopThreshold: 0.0, stepsMode: 1, clockRate: 0, dacTaps: 0, runglerInvert: 0,
                filtMode: 0, filtSource: 4, volume: 0.68
            ),
            seedState: BenjolinSeedState(reg: [1, 0, 1, 1, 0, 1, 0, 1], phase1: 0.17, phase2: 0.64, prevPul2: 1)
        ),
        ExactPreset(
            id: "fac-clockwork-insect",
            name: "Clockwork Beetle Swarm",
            tag: "127-Step Glitch",
            factory: true,
            params: BenjolinParams(
                osc1Freq: 0.81, osc1Rungler: 0.68, osc2Freq: 0.49, osc2Rungler: 0.58,
                crossFm: 0.19, filtCutoff: 0.66, filtRes: 0.78, filtRungler: 0.72, filtSweep: 0.34,
                loopThreshold: 0.04, stepsMode: 1, clockRate: 1, dacTaps: 1, runglerInvert: 0,
                filtMode: 2, filtSource: 2, volume: 0.60
            ),
            seedState: BenjolinSeedState(reg: [0, 1, 1, 1, 0, 0, 1, 0], phase1: 0.71, phase2: 0.09, prevPul2: 0)
        )
    ]
}
