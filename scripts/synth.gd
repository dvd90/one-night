class_name Synth
extends RefCounted
## Node-free placeholder audio: every sound in the slice is synthesized into
## an AudioStreamWAV at startup. No audio assets, no licences, tiny web export.
# ponytail: crunchy on purpose and good enough to judge combat feel. Swap for
# a real SFX bank + AudioStreamInteractive stems in M6 (ROADMAP).

const RATE := 22050
## 100 BPM in 16th notes; 64 steps = four bars.
const STEP_SECONDS := 0.15
const LOOP_STEPS := 64
## Bass line as semitone offsets from A1 (55 Hz), one bar, repeated.
const BASS_LINE: Array[int] = [0, 0, 12, 0, 0, 0, 10, 0, 3, 3, 15, 3, 5, 5, 17, 7]


## Body blow: a falling sine thump with a noise crack on top.
static func thump(seconds: float, from_hz: float, to_hz: float, noise: float) -> AudioStreamWAV:
	var rng := _rng()
	var count := int(seconds * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i: int in count:
		var t := float(i) / float(count)
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		var crack := rng.randf_range(-1.0, 1.0) * noise * exp(-t * 14.0)
		samples[i] = (sin(phase) + crack) * exp(-t * 5.0) * 0.8
	return _to_wav(samples, false)


## Swing through air: low-passed noise that swells and fades.
static func whoosh(seconds: float) -> AudioStreamWAV:
	var rng := _rng()
	var count := int(seconds * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i: int in count:
		var t := float(i) / float(count)
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.25)
		samples[i] = low * sin(PI * t) * 0.6
	return _to_wav(samples, false)


## Blocked hit: two detuned square tones, fast decay.
static func clank(seconds: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in count:
		var t := float(i) / RATE
		var tone := signf(sin(TAU * 880.0 * t)) + signf(sin(TAU * 1320.0 * t))
		samples[i] = tone * 0.25 * exp(-float(i) / float(count) * 6.0)
	return _to_wav(samples, false)


## Four-bar loop. The base layer is the bass line; the combat layer (kick,
## hat, lead) is the same length so both players stay in sync when started
## together and the director can fade combat in and out.
static func music_loop(combat_layer: bool) -> AudioStreamWAV:
	var rng := _rng()
	var step_samples := int(STEP_SECONDS * RATE)
	var samples := PackedFloat32Array()
	samples.resize(step_samples * LOOP_STEPS)
	var low := 0.0
	for step: int in LOOP_STEPS:
		var hz := 55.0 * pow(2.0, float(BASS_LINE[step % BASS_LINE.size()]) / 12.0)
		for i: int in step_samples:
			var t := float(i) / RATE
			var decay := float(i) / float(step_samples)
			var value := 0.0
			if combat_layer:
				if step % 4 == 0:
					value += sin(TAU * (45.0 * t + 105.0 * (1.0 - exp(-t * 30.0)) / 30.0)) \
							* exp(-decay * 4.0) * 0.9
				if step % 2 == 1:
					value += rng.randf_range(-1.0, 1.0) * exp(-decay * 12.0) * 0.18
				value += signf(sin(TAU * hz * 4.0 * t)) * exp(-decay * 5.0) * 0.1
			else:
				var saw := fmod(hz * t, 1.0) * 2.0 - 1.0
				low = lerpf(low, saw, 0.12)
				value = low * exp(-decay * 2.5) * 0.7
			samples[step * step_samples + i] = value
	return _to_wav(samples, true)


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


## Fixed seed: the same noise every run, so audio is deterministic too.
static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1979
	return rng
