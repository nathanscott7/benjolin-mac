import Foundation

/// Real-time allocation-free 8-bit shift register stored inline (no heap Array COW on audio thread).
struct ShiftRegister8: Sendable {
    var b0: Int = 1
    var b1: Int = 0
    var b2: Int = 1
    var b3: Int = 1
    var b4: Int = 0
    var b5: Int = 0
    var b6: Int = 1
    var b7: Int = 0

    subscript(index: Int) -> Int {
        get {
            switch index {
            case 0: return b0
            case 1: return b1
            case 2: return b2
            case 3: return b3
            case 4: return b4
            case 5: return b5
            case 6: return b6
            case 7: return b7
            default: return 0
            }
        }
        set {
            let v = newValue != 0 ? 1 : 0
            switch index {
            case 0: b0 = v
            case 1: b1 = v
            case 2: b2 = v
            case 3: b3 = v
            case 4: b4 = v
            case 5: b5 = v
            case 6: b6 = v
            case 7: b7 = v
            default: break
            }
        }
    }

    mutating func shiftIn(_ newBit: Int) {
        b7 = b6
        b6 = b5
        b5 = b4
        b4 = b3
        b3 = b2
        b2 = b1
        b1 = b0
        b0 = newBit != 0 ? 1 : 0
    }

    func toArray() -> [Int] {
        [b0, b1, b2, b3, b4, b5, b6, b7]
    }

    mutating func load(from arr: [Int]) {
        guard arr.count == 8 else { return }
        for i in 0..<8 { self[i] = arr[i] }
    }
}

/// Exact 2x-oversampled Rob Hordijk Benjolin DSP engine.
/// Designed for zero heap allocation inside the CoreAudio real-time render callback.
final class BenjolinDSP: @unchecked Sendable {
    private(set) var sampleRate: Double
    private var osRate: Double

    // Target & smoothed parameters
    var target = BenjolinParams.defaultInit
    private var sOsc1Freq: Double = 0.615
    private var sOsc1Rungler: Double = 0.36
    private var sOsc2Freq: Double = 0.355
    private var sOsc2Rungler: Double = 0.24
    private var sCrossFm: Double = 0.0
    private var sFiltCutoff: Double = 0.51
    private var sFiltRes: Double = 0.72
    private var sFiltRungler: Double = 0.52
    private var sFiltSweep: Double = 0.16
    private var sLoopThreshold: Double = 0.0
    private var sVolume: Double = 0.65
    private var sPitchBend: Double = 0.0

    // Exact circuit state
    var phase1: Double = 0.12
    var phase2: Double = 0.37
    var prevPul2: Int = 0
    var tri1: Double = -1.0
    var tri2: Double = -1.0

    var reg = ShiftRegister8()
    private(set) var dacStep: Int = 2
    private(set) var runglerCV: Double = -0.428571

    // 2-pole ZDF TPT SVF state
    private var ic1eq: Double = 0.0
    private var ic2eq: Double = 0.0
    private var lastBp: Double = 0.0

    // DC Blocker
    private var dcX1: Double = 0.0
    private var dcY1: Double = 0.0

    // Deterministic thermal seed for BP-SINE self-oscillation start
    private var seed: UInt32 = 0x5A3C19

    // Preallocated scratch telemetry buffers owned by audio thread
    var scopeWave = Array<Float>(repeating: 0, count: 256)
    var scopeRung = Array<Float>(repeating: 0, count: 256)
    var scopeTri1 = Array<Float>(repeating: 0, count: 256)
    var scopeIdx: Int = 0

    init(sampleRate: Double = 48000.0) {
        self.sampleRate = max(8000.0, sampleRate)
        self.osRate = self.sampleRate * 2.0
        recomputeDac()
    }

    func setSampleRate(_ sr: Double) {
        self.sampleRate = max(8000.0, sr)
        self.osRate = self.sampleRate * 2.0
    }

    static func oscFreqHz(_ norm: Double) -> Double {
        let x = min(1.0, max(0.0, norm))
        let fMin = 0.022
        let fMax = 8000.0
        // Smooth curve hitting ~35 Hz at noon (x = 0.5), matching Rob Hordijk's hardware
        let p = x + 0.303 * x * (1.0 - x)
        return fMin * pow(fMax / fMin, p)
    }

    static func freqToOscNorm(_ hz: Double) -> Double {
        let fMin = 0.022
        let fMax = 8000.0
        let clamped = min(fMax, max(fMin, hz))
        let p = log(clamped / fMin) / log(fMax / fMin)
        let disc = max(0.0, 1.303 * 1.303 - 4.0 * 0.303 * p)
        return min(1.0, max(0.0, (1.303 - sqrt(disc)) / (2.0 * 0.303)))
    }

    static func filterCutoffHz(_ norm: Double) -> Double {
        let x = min(1.0, max(0.0, norm))
        return 28.0 * pow(500.0, x)
    }

    func applyParams(_ params: BenjolinParams, snap: Bool) {
        self.target = params
        if snap {
            sOsc1Freq = params.osc1Freq
            sOsc1Rungler = params.osc1Rungler
            sOsc2Freq = params.osc2Freq
            sOsc2Rungler = params.osc2Rungler
            sCrossFm = params.crossFm
            sFiltCutoff = params.filtCutoff
            sFiltRes = params.filtRes
            sFiltRungler = params.filtRungler
            sFiltSweep = params.filtSweep
            sLoopThreshold = params.loopThreshold
            sVolume = params.volume
            sPitchBend = params.pitchBend
        }
        recomputeDac()
    }

    func loadExactSeed(_ seedState: BenjolinSeedState) {
        reg.load(from: seedState.reg)
        phase1 = seedState.phase1
        phase2 = seedState.phase2
        prevPul2 = seedState.prevPul2 != 0 ? 1 : 0
        ic1eq = 0.0
        ic2eq = 0.0
        lastBp = 0.0
        dcX1 = 0.0
        dcY1 = 0.0
        seed = 0x5A3C19
        recomputeDac()
    }

    func toggleBit(_ index: Int) {
        guard index >= 0 && index < 8 else { return }
        reg[index] = reg[index] == 0 ? 1 : 0
        recomputeDac()
    }

    func snapshotSeedState() -> BenjolinSeedState {
        BenjolinSeedState(
            reg: reg.toArray(),
            phase1: (phase1 * 1e8).rounded() / 1e8,
            phase2: (phase2 * 1e8).rounded() / 1e8,
            prevPul2: prevPul2
        )
    }

    private func recomputeDac() {
        let bA: Int
        let bB: Int
        let bC: Int
        if target.dacTaps == 0 {
            bA = reg.b5
            bB = reg.b6
            bC = reg.b7
        } else {
            bA = reg.b1
            bB = reg.b3
            bC = reg.b6
        }
        dacStep = bA + (bB << 1) + (bC << 2)
        let centered = (Double(dacStep) / 3.5) - 1.0
        runglerCV = target.runglerInvert != 0 ? -centered : centered
    }

    private func clockRungler() {
        let thresh = sLoopThreshold * 1.02
        let dataBit = (tri1 < thresh) ? 1 : 0
        let fbBit = (target.stepsMode == 0) ? reg.b7 : (reg.b5 ^ reg.b6)
        let newBit = dataBit ^ fbBit

        reg.shiftIn(newBit)

        if target.stepsMode == 1 {
            let sum = reg.b0 + reg.b1 + reg.b2 + reg.b3 + reg.b4 + reg.b5 + reg.b6
            if sum == 0 { reg.b0 = 1 }
        }
        recomputeDac()
    }

    @inline(__always)
    func stepSample() -> Float {
        let alpha = 0.009
        sOsc1Freq += (target.osc1Freq - sOsc1Freq) * alpha
        sOsc1Rungler += (target.osc1Rungler - sOsc1Rungler) * alpha
        sOsc2Freq += (target.osc2Freq - sOsc2Freq) * alpha
        sOsc2Rungler += (target.osc2Rungler - sOsc2Rungler) * alpha
        sCrossFm += (target.crossFm - sCrossFm) * alpha
        sFiltCutoff += (target.filtCutoff - sFiltCutoff) * alpha
        sFiltRes += (target.filtRes - sFiltRes) * alpha
        sFiltRungler += (target.filtRungler - sFiltRungler) * alpha
        sFiltSweep += (target.filtSweep - sFiltSweep) * alpha
        sLoopThreshold += (target.loopThreshold - sLoopThreshold) * alpha
        sVolume += (target.volume - sVolume) * alpha
        sPitchBend += (target.pitchBend - sPitchBend) * alpha

        let baseF1 = BenjolinDSP.oscFreqHz(sOsc1Freq) * pow(2.0, sPitchBend)
        let baseF2 = BenjolinDSP.oscFreqHz(sOsc2Freq)
        let baseFc = BenjolinDSP.filterCutoffHz(sFiltCutoff)

        var outAcc = 0.0

        for _ in 0..<2 {
            let rMod1 = runglerCV * sOsc1Rungler * 6.0 * 0.93
            let rMod2 = runglerCV * sOsc2Rungler * 6.0 * 0.93

            let fm1 = tri2 * sCrossFm * 3.8
            let fm2 = tri1 * sCrossFm * 3.8

            let maxFreq = osRate * 0.42
            let f1 = min(maxFreq, max(0.01, baseF1 * pow(2.0, rMod1 + fm1)))
            let f2 = min(maxFreq, max(0.01, baseF2 * pow(2.0, rMod2 + fm2)))

            phase1 += f1 / osRate
            if phase1 >= 1.0 { phase1 -= floor(phase1) }
            phase2 += f2 / osRate
            if phase2 >= 1.0 { phase2 -= floor(phase2) }

            let t1 = phase1 < 0.5 ? (phase1 * 4.0 - 1.0) : (3.0 - phase1 * 4.0)
            let t2 = phase2 < 0.5 ? (phase2 * 4.0 - 1.0) : (3.0 - phase2 * 4.0)
            tri1 = t1
            tri2 = t2

            let pul1 = t1 >= 0.0 ? 1 : 0
            let pul2 = t2 >= 0.0 ? 1 : 0

            if target.clockRate == 0 {
                if pul2 == 1 && prevPul2 == 0 { clockRungler() }
            } else {
                if pul2 != prevPul2 { clockRungler() }
            }
            prevPul2 = pul2

            let pwm = t1 > t2 ? 1.0 : -1.0
            let xorSig = (pul1 ^ pul2) != 0 ? 1.0 : -1.0

            let v0: Double
            let src = target.filtSource
            switch src {
            case 0:
                v0 = pwm * 0.52 + runglerCV * 0.09
            case 1:
                v0 = xorSig * 0.52 + runglerCV * 0.08
            case 2:
                v0 = (pwm * 0.34 + xorSig * 0.34) + runglerCV * 0.08
            case 3:
                v0 = t1 * 0.42 + t2 * 0.42
            default:
                seed = seed &* 1664525 &+ 1013904223
                let tinyNoise = ((Double(seed) / 4294967296.0) - 0.5) * 0.0004
                v0 = tanh(lastBp * 1.18) + tinyNoise
            }

            let fModOct = (runglerCV * sFiltRungler * 5.2) + (t2 * sFiltSweep * 4.6)
            let fc = min(osRate * 0.41, max(18.0, baseFc * pow(2.0, fModOct)))

            let g = tan(Double.pi * fc / osRate)
            let resShape = pow(max(0.0, sFiltRes), 0.72)
            let k = (src == 4)
                ? max(0.015, 1.5 * (1.0 - 0.99 * resShape))
                : (2.0 * (1.0 - 0.978 * resShape))

            let a1 = 1.0 / (1.0 + g * (g + k))
            let a2 = g * a1
            let a3 = g * a2

            let v3 = v0 - ic2eq
            let v1 = a1 * ic1eq + a2 * v3
            let v2 = ic2eq + a2 * ic1eq + a3 * v3

            ic1eq = tanh((2.0 * v1 - ic1eq) * 0.85) / 0.85
            ic2eq = tanh((2.0 * v2 - ic2eq) * 0.92) / 0.92

            let lp = v2
            let bp = v1
            let hp = v0 - k * v1 - v2
            lastBp = bp

            switch target.filtMode {
            case 1: outAcc += bp
            case 2: outAcc += hp
            default: outAcc += lp
            }
        }

        let rawOut = outAcc * 0.5
        let dcOut = rawOut - dcX1 + 0.9991 * dcY1
        dcX1 = rawOut
        dcY1 = dcOut

        return Float(tanh(dcOut * 1.15) * sVolume * 0.78)
    }
}
