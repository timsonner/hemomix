# Hemomix

Hemomix is a Blood 0.0.19 audio mixer inspired by Tim Sonner's PipeWire live mixer [Omamix](https://github.com/timsonner/omamix). Slice 1 is the pure Blood DSP core, JSON scene engine, and an offline CLI. The mixer core has no PipeWire dependency and no `needs` in the DSP functions.

Each strip applies trim, a high-pass biquad, a 10-band parametric EQ, a compressor, a linearly ramped fader, stereo balance, and mute. Strips sum onto the Mix Mic master bus, then the master compressor and a true-peak limiter with a configurable ceiling. Peak and RMS meters report dBFS.

## Requirements

- Blood 0.0.19
- Clang 16 or newer
- `lld`

```sh
blood --version
clang --version
```

## Build and test

```sh
blood test
blood check
blood lint
blood build hemomix.main -o hemomix
```

`blood test` runs the DSP, meter, limiter, summing, WAV, and scene JSON tests, including seeded property tests.

## CLI

Write a default scene:

```sh
./hemomix init-scene --out scene.json
```

Mix stereo WAV files through a scene, or through the built-in default scene when `--scene` is omitted:

```sh
./hemomix mix --scene scene.json --out mix.wav voice.wav desktop.wav
./hemomix mix --out mix.wav voice.wav desktop.wav
```

If no input paths are given, Hemomix reads each strip `source` from the scene. The CLI writes a 32-bit float stereo WAV and prints per-strip and master peak/RMS dBFS telemetry.

Input WAVs must be mono or stereo 16-bit PCM or 32-bit float, and every file in one mix must share a sample rate. Mono files are copied to both channels.

## Scene JSON

A scene stores strip names, optional source paths, trim, fader, pan, mute, high-pass, EQ bands, compressors, and master limiter settings. Missing fields keep the mixer defaults: 0 dB trim and fader, center pan, mute off, high-pass off, flat EQ, compressors bypassed, limiter on at -1 dBTP with 5 ms lookahead.

`load_scene` and `save_scene` use `needs { std.sys.Fs }`, so tests can swap in `std.sys.MemFs`.

## Roadmap

Slice 2: native GPU mixer UI with Blood `pkg/ui`, showing strips, meters, EQ, compressors, and the master limiter.

Slice 3: PipeWire integration through `libpipewire` C FFI or an `omamix-pw` bridge, publishing Mix Mic as a virtual source while the Blood DSP core stays host-agnostic.
