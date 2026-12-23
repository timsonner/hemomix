# Hemomix architecture

Hemomix is a Blood 0.0.19 mixer. The DSP core, scene model, node contract, and fan-out helpers are pure. Scene load and save, WAV I/O, the CLI, and the UI host are the only layers that use `needs`.

## Signal order

Per strip, after optional noise reduction on the raw input:

1. Noise reduction when `nr_enabled` is true. `nr_mix` defaults to 1.0 and clamps to 0..1.
2. Trim.
3. High-pass, Butterworth Q, default 80 Hz, range 20 to 400 Hz, off by default.
4. 10-band peaking EQ on ISO centers 31.5 Hz to 16 kHz. Default Q is the one-octave bandwidth Q. Band gain clamps to -12..+12 dB. EQ off publishes a dry strip and keeps stored bands.
5. Compressor. Defaults: threshold -18 dB, ratio 4, attack 10 ms, release 100 ms, knee 0 dB, makeup 0 dB, bypassed. Knee 0 keeps the hard-knee curve.
6. 10 ms linear fader and mute ramps.
7. Balance pan.
8. Duck gain. Ducking is off by default. The sidechain strip and strips with `duck_exclude` are not ducked. The detector reads the sidechain left channel and is aligned with the noise-reduction delay.
9. Strip meter.

Master bus:

1. Sum.
2. Master high-pass and 10-band EQ, same defaults as a strip, applied before the master fader.
3. Master fader.
4. Master compressor.
5. True-peak lookahead limiter, on by default, -1 dBTP, 5 ms lookahead.
6. Master meter.

Noise reduction uses a 48 kHz RNNoise frame. Delay is 960 samples at 48 kHz, or the ceiling of that ratio at other rates, clamped to `NR_ALIGN_CAP` (7680 samples). Sample rates are sanitized to 1..768000 Hz. While any strip has noise reduction active, every strip is delayed by the same amount and the change uses a 15 ms equal-power crossfade. Disabled noise reduction adds no delay. Delay-line indexing is skipped when the delay is 0 or the align index is outside the buffer.

The default scene leaves EQ, noise reduction, ducking, and both compressors off, with knee 0 and the limiter on. That path stays bit-identical to the Slice 2 mixer for the same inputs.

## Dual publish

The mix engine produces one post-limiter stereo buffer. `fan_out` copies that buffer to the published outputs. The second output adds no DSP and no latency.

`published_nodes(compatibility_mode)` always includes:

- `hemomix.mix-mic`, description `Hemomix Mix Mic`, `media.class` `Audio/Source/Virtual`, `node.virtual` true, `hemomix.owned` true, `object.linger` false.

When `compatibility_mode` is true, the default, it also includes:

- `hemomix.out`, description `Hemomix Out`, `media.class` `Audio/Source`, `hemomix.owned` true, `object.linger` false.

The plain `hemomix.out` node does not set `node.virtual`. Apps that list only `media.class == "Audio/Source"` can see it. `compatibility_mode` false publishes only the virtual Mix Mic. `fan_out` then returns an empty plain buffer and `plain_enabled` false.

`hemomix nodes` prints the contract for a scene so the property list can be checked without PipeWire.

## Slice 2 publish state machine

Slice 2 owns the pure contract, fan-out, scene flag, CLI, and UI toggle. It does not open a PipeWire connection.

`publish_startup(compatibility_mode)` lists the nodes to create at start.
`publish_transition(from, to)` computes the delta when `compatibility_mode` changes:
- toggle off removes `hemomix.out` and leaves `hemomix.mix-mic` in place
- toggle on creates `hemomix.out` again
`publish_teardown(compatibility_mode)` removes every published node on shutdown: Mix Mic always, and `hemomix.out` when compatibility mode is on.

`MixEngine.set_compatibility_mode` applies the scene flag and returns that transition delta. UI shutdown computes `publish_teardown`.

## Slice 3 backend

Live PipeWire node creation is not in this tree. The Slice 3 backend will apply `publish_startup`, `publish_transition`, and `publish_teardown`, create nodes from `published_nodes`, and feed both nodes from the same mix buffer.

A plain `Audio/Source` backed by `support.null-audio-sink` gets no input ports, so the backend must use a source stream or a filter node with output ports for `hemomix.out`.

## Noise reduction model

The RNNoise weights are the nnnoiseless 0.5.2 model, embedded as bytes. nnnoiseless is BSD-3-Clause and is derived from Xiph RNNoise. Hemomix does not link a system denoise library.
