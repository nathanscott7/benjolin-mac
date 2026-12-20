# BENJOLIN for macOS (Native Swift + CoreAudio + CoreMIDI)

A native macOS 13+ emulation of Rob Hordijk's **Benjolin** chaotic synthesizer, built with **SwiftUI**, real-time **AVAudioEngine / CoreAudio**, automatic **CoreMIDI** integration for the **Alesis VI49**, an **Exact Preset Vault**, and a pastel cel-shaded storybook aesthetic.

## Features
- **Exact 2×-Oversampled Benjolin DSP (`BenjolinDSP.swift`)**:
  - Dual wide-range triangle/pulse oscillators (~0.022 Hz – 8 kHz, ~35 Hz at noon) with authentic non-1V/oct Rungler pitch modulation and optional triangle Cross-FM.
  - 8-bit CMOS Rungler shift register (`CD4021` + XOR feedback + 3-bit R-2R DAC) with clickable bits, 8-LOOP / CHAOS / 16-LOOP comparator, 8/16 vs 127-step LFSR, 1×/2× clock edges, 6·7·8 vs 2·4·7 DAC taps, and +CV/-CV polarity.
  - Triangle-vs-triangle PWM comparator (+ `XOR`, `MIX`, `TRI`, and Rob Hordijk's self-oscillating `SINE` BP-feedback mode) into a 2-pole ZDF TPT State Variable Filter (`LP / BP / HP`) with OTA soft saturation.
- **Automatic Alesis VI49 CoreMIDI Support (`AlesisVI49Controller.swift`)**:
  - Zero browser permissions — connects straight to macOS CoreMIDI and hot-plugs automatically.
  - Pre-mapped to VI49 factory defaults: **12 Knobs (`CC 20–31`)**, **16 Pads (`Notes 36–51`)** across 2 banks (`RUNGLER / FX` and `PRESETS 1–16`), **Mod Wheel (`CC 1`)**, **Pitch Wheel**, **Playable Keys → OSC 1**, **Transport (`CC 114–119`)**, and persistent 1-click **MIDI Learn**.
- **Exact Preset Vault (`PresetStore.swift`)**:
  - Saves exact floating-point parameters, switch states, 8-bit shift register state, and oscillator phases to `~/Library/Application Support/Benjolin/exact_presets.json` with native macOS **Import / Export JSON** dialogs (100% compatible with the web version's preset JSON).

## How to Build & Run on Your Mac

### Option A — Xcode (One Click)
1. Double-click `Package.swift` (or run `open Package.swift` in Terminal).
2. Wait a second for Xcode to open the package, select **My Mac**, and press **`Cmd + R`**.

### Option B — Build Standalone `Benjolin.app` & `Benjolin.dmg` in Terminal
```bash
chmod +x scripts/build_app.sh
./scripts/build_app.sh
open dist/Benjolin.app
```
Drag `Benjolin.app` from `dist/Benjolin.dmg` into your **Applications** folder!

### Option C — Auto-Build via GitHub Actions (No Xcode Required)
Push this folder to GitHub and trigger the **Build macOS Benjolin App** workflow under the **Actions** tab to download a pre-built `Benjolin.dmg` directly.

## Keyboard Shortcuts
- `Cmd + P`: Power On / Standby
- `Cmd + M`: Mutate ±10%
- `Cmd + R`: Roll Random Chaos
- `Cmd + Shift + R`: Reseed Exact Shift Register
- `Cmd + S`: Quick-Save Exact Preset
- `Cmd + O` / `Cmd + E`: Import / Export Preset JSON
- `Cmd + K`: Rescan CoreMIDI (Alesis VI49)
