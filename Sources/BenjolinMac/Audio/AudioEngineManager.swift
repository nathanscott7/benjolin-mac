import AVFAudio
import Foundation
import os

/// Snapshot sent from the audio thread to the SwiftUI layer at ~60 fps.
struct TelemetrySnapshot: Sendable {
    var wave: [Float]
    var rungler: [Float]
    var tri1: [Float]
    var reg: [Int]
    var dacStep: Int
    var peak: Float
    var seedState: BenjolinSeedState

    static let empty = TelemetrySnapshot(
        wave: Array(repeating: 0, count: 256),
        rungler: Array(repeating: 0, count: 256),
        tri1: Array(repeating: 0, count: 256),
        reg: [1, 0, 1, 1, 0, 0, 1, 0],
        dacStep: 2,
        peak: 0,
        seedState: BenjolinSeedState()
    )
}

/// Thread-safe command/telemetry mailbox between MainActor and the real-time CoreAudio callback.
final class AudioSharedMailbox: @unchecked Sendable {
    struct State {
        var params = BenjolinParams.defaultInit
        var paramsDirty = false
        var snapParams = false
        var pendingSeed: BenjolinSeedState? = nil
        var pendingBitToggleMask: UInt8 = 0

        // Telemetry ring buffers (preallocated fixed 256 elements)
        var waveRing = Array<Float>(repeating: 0, count: 256)
        var rungRing = Array<Float>(repeating: 0, count: 256)
        var tri1Ring = Array<Float>(repeating: 0, count: 256)
        var ringIndex: Int = 0
        var decim: Int = 0
        var peak: Float = 0
        var reg = ShiftRegister8()
        var dacStep: Int = 2
        var phase1: Double = 0.12
        var phase2: Double = 0.37
        var prevPul2: Int = 0
    }

    let lock = OSAllocatedUnfairLock(initialState: State())
}

/// Manages CoreAudio playback via AVAudioEngine + AVAudioSourceNode.
@MainActor
final class AudioEngineManager: ObservableObject {
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var sampleRate: Double = 48000.0
    @Published private(set) var errorMessage: String? = nil
    @Published private(set) var telemetry: TelemetrySnapshot = .empty

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let dsp = BenjolinDSP(sampleRate: 48000.0)
    private let mailbox = AudioSharedMailbox()
    private var uiTimer: Timer?

    init() {
        setupAudioGraph()
        startTelemetryTimer()
    }

    private func setupAudioGraph() {
        let outputFormat = engine.outputNode.outputFormat(forBus: 0)
        let sr = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 48000.0
        sampleRate = sr
        dsp.setSampleRate(sr)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2) else {
            errorMessage = "Could not initialize stereo audio format."
            return
        }

        let dspRef = self.dsp
        let boxRef = self.mailbox
        var localWave = Array<Float>(repeating: 0, count: 256)
        var localRung = Array<Float>(repeating: 0, count: 256)
        var localTri1 = Array<Float>(repeating: 0, count: 256)
        var localIdx = 0

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            // Pull pending commands non-blockingly (trylock so real-time thread never stalls)
            boxRef.lock.withLockIfAvailable { st in
                if st.paramsDirty {
                    dspRef.applyParams(st.params, snap: st.snapParams)
                    st.paramsDirty = false
                    st.snapParams = false
                }
                if let seed = st.pendingSeed {
                    dspRef.loadExactSeed(seed)
                    st.pendingSeed = nil
                }
                if st.pendingBitToggleMask != 0 {
                    for bit in 0..<8 where (st.pendingBitToggleMask & (1 << bit)) != 0 {
                        dspRef.toggleBit(bit)
                    }
                    st.pendingBitToggleMask = 0
                }
            }

            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            var localPeak: Float = 0

            let ch0 = abl.count > 0 ? abl[0].mData?.assumingMemoryBound(to: Float.self) : nil
            let ch1 = abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil

            for i in 0..<frames {
                let sample = dspRef.stepSample()
                ch0?[i] = sample
                ch1?[i] = sample
                let a = abs(sample)
                if a > localPeak { localPeak = a }

                if (i & 1) == 0 {
                    localWave[localIdx] = sample
                    localRung[localIdx] = Float(dspRef.runglerCV)
                    localTri1[localIdx] = Float(dspRef.tri1)
                    localIdx = (localIdx + 1) & 255
                }
            }

            // Single non-blocking telemetry handoff per render buffer
            boxRef.lock.withLockIfAvailable { st in
                for k in 0..<256 {
                    st.waveRing[k] = localWave[k]
                    st.rungRing[k] = localRung[k]
                    st.tri1Ring[k] = localTri1[k]
                }
                st.ringIndex = localIdx
                if localPeak > st.peak { st.peak = localPeak }
                st.reg = dspRef.reg
                st.dacStep = dspRef.dacStep
                st.phase1 = dspRef.phase1
                st.phase2 = dspRef.phase2
                st.prevPul2 = dspRef.prevPul2
            }

            return noErr
        }

        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    func start() {
        guard !isRunning else { return }
        do {
            try engine.start()
            isRunning = true
            errorMessage = nil
        } catch {
            errorMessage = "Audio start error: \(error.localizedDescription)"
            isRunning = false
        }
    }

    func stop() {
        guard isRunning else { return }
        engine.pause()
        isRunning = false
        telemetry.peak = 0
    }

    func togglePower() {
        if isRunning { stop() } else { start() }
    }

    func updateParams(_ params: BenjolinParams, snap: Bool = false) {
        mailbox.lock.withLock { st in
            st.params = params
            st.paramsDirty = true
            st.snapParams = st.snapParams || snap
            if !isRunning {
                // Keep offline DAC display updated even in standby
                let bA = params.dacTaps == 0 ? st.reg.b5 : st.reg.b1
                let bB = params.dacTaps == 0 ? st.reg.b6 : st.reg.b3
                let bC = params.dacTaps == 0 ? st.reg.b7 : st.reg.b6
                st.dacStep = bA + (bB << 1) + (bC << 2)
            }
        }
        if !isRunning {
            refreshTelemetry()
        }
    }

    func loadExactSeed(_ seed: BenjolinSeedState) {
        mailbox.lock.withLock { st in
            st.pendingSeed = seed
            st.reg.load(from: seed.reg)
            st.phase1 = seed.phase1
            st.phase2 = seed.phase2
            st.prevPul2 = seed.prevPul2
            let bA = st.params.dacTaps == 0 ? st.reg.b5 : st.reg.b1
            let bB = st.params.dacTaps == 0 ? st.reg.b6 : st.reg.b3
            let bC = st.params.dacTaps == 0 ? st.reg.b7 : st.reg.b6
            st.dacStep = bA + (bB << 1) + (bC << 2)
        }
        refreshTelemetry()
    }

    func toggleShiftRegisterBit(_ index: Int) {
        guard index >= 0 && index < 8 else { return }
        mailbox.lock.withLock { st in
            st.pendingBitToggleMask ^= UInt8(1 << index)
            if !isRunning {
                st.reg[index] = st.reg[index] == 0 ? 1 : 0
                let bA = st.params.dacTaps == 0 ? st.reg.b5 : st.reg.b1
                let bB = st.params.dacTaps == 0 ? st.reg.b6 : st.reg.b3
                let bC = st.params.dacTaps == 0 ? st.reg.b7 : st.reg.b6
                st.dacStep = bA + (bB << 1) + (bC << 2)
            }
        }
        refreshTelemetry()
    }

    func currentExactSeedState() -> BenjolinSeedState {
        mailbox.lock.withLock { st in
            BenjolinSeedState(
                reg: st.reg.toArray(),
                phase1: (st.phase1 * 1e8).rounded() / 1e8,
                phase2: (st.phase2 * 1e8).rounded() / 1e8,
                prevPul2: st.prevPul2
            )
        }
    }

    private func startTelemetryTimer() {
        uiTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshTelemetry()
            }
        }
    }

    private func refreshTelemetry() {
        let snap: TelemetrySnapshot = mailbox.lock.withLock { st in
            var w = Array<Float>(repeating: 0, count: 256)
            var r = Array<Float>(repeating: 0, count: 256)
            var t = Array<Float>(repeating: 0, count: 256)
            let start = st.ringIndex
            for i in 0..<256 {
                let k = (start + i) & 255
                w[i] = st.waveRing[k]
                r[i] = st.rungRing[k]
                t[i] = st.tri1Ring[k]
            }
            let pk = st.peak
            st.peak *= 0.65
            let seed = BenjolinSeedState(
                reg: st.reg.toArray(),
                phase1: (st.phase1 * 1e8).rounded() / 1e8,
                phase2: (st.phase2 * 1e8).rounded() / 1e8,
                prevPul2: st.prevPul2
            )
            return TelemetrySnapshot(
                wave: w,
                rungler: r,
                tri1: t,
                reg: st.reg.toArray(),
                dacStep: st.dacStep,
                peak: isRunning ? pk : 0,
                seedState: seed
            )
        }
        self.telemetry = snap
    }
}
