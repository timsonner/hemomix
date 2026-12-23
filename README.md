# Hemomix

Hemomix is a Blood 0.0.19 audio mixer inspired by Tim Sonner's PipeWire live mixer [Omamix](https://github.com/timsonner/omamix). Slice 2 adds the native Blood `pkg/ui` mixer screen on top of the Slice 1 DSP core, JSON scene engine, and offline CLI.

![Hemomix main mixer screen](docs/screenshots/hemomix-main.png)

Main mixer screen: Mic, Music, Browser, and Discord strips with trim, pan, HPF/EQ/COMP badges, vertical faders, and peak/RMS meters, plus the Mix Mic master bus, limiter ceiling, and stereo output meters. Captured from the running Blood UI at 1440×900 logical pixels (2× backing, 2880×1800 PNG).

Each strip applies trim, a high-pass biquad, a 10-band parametric EQ, a compressor, a linearly ramped fader, stereo balance, and mute. Strips sum onto the Mix Mic master bus, then the master compressor and a true-peak limiter with a configurable ceiling. Peak and RMS meters report dBFS.

## Requirements

- Blood 0.0.19
- Clang 16 or newer for the CLI and DSP tests
- Clang 19 or newer to compile the Linux `pkg/ui` host (`#embed` in the wgpu shader blob)
- `lld`

Linux UI runtime and build libraries:

- `wgpu-native` v29 in `/usr/local` (`libwgpu_native.so` and `webgpu` headers)
- FreeType, HarfBuzz, Fontconfig
- Wayland and/or XCB
- A Vulkan driver (`mesa-vulkan-drivers` provides lavapipe for headless machines)

```sh
blood --version
clang --version
```

The Blood `pkg/ui`, `pkg/ui/app`, and `pkg/abi` sources used by the mixer live in `vendor/` as workspace members. Blood 0.0.19 compiles fetched `.Blood` packages with `-fno-gnu-inline-asm`, and the Linux UI host emits ELF dependency records with GNU inline assembly, so Hemomix vendors those packages locally.

## Build and test

```sh
blood test
blood check
blood lint
blood build hemomix.main -o hemomix
```

`blood test` runs the DSP, meter, limiter, summing, WAV, scene JSON, and mixer UI state tests, including seeded property tests.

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

## Mixer UI

Open the native mixer window on the Broadcast demo scene:

```sh
./hemomix ui
```

The window shows the active scene name, sample rate, strip controls, and Mix Mic master. Faders, mute, trim, pan, HPF, EQ, and compressor toggles write through to the same `Scene` / `MixEngine` state the CLI uses. Until PipeWire lands in Slice 3, the UI meters a built-in demo tone bed so the main screen is readable offline.

Headless capture, including CI and machines without a display, uses the Blood Linux host flags:

```sh
./hemomix ui --headless-render docs/screenshots/hemomix-main.png --frames 24
```

`--headless-render` draws through wgpu-native and Vulkan into an offscreen target and writes a PNG. On a GPU-less Linux VM, install `mesa-vulkan-drivers` and point Vulkan at lavapipe if needed:

```sh
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
export LD_LIBRARY_PATH=/usr/local/lib:$LD_LIBRARY_PATH
```

A live window needs `WAYLAND_DISPLAY` or `DISPLAY`.

## Scene JSON

A scene stores strip names, optional source paths, trim, fader, pan, mute, high-pass, EQ bands, compressors, and master limiter settings. Missing fields keep the mixer defaults: 0 dB trim and fader, center pan, mute off, high-pass off, flat EQ, compressors bypassed, limiter on at -1 dBTP with 5 ms lookahead.

`load_scene` and `save_scene` use `needs { std.sys.Fs }`, so tests can swap in `std.sys.MemFs`.

## Roadmap

Slice 2: native GPU mixer UI with Blood `pkg/ui`, showing strips, meters, EQ, compressors, and the master limiter.

Slice 3: PipeWire integration through `libpipewire` C FFI or an `omamix-pw` bridge, publishing Mix Mic as a virtual source while the Blood DSP core stays host-agnostic.
