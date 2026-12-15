class_name Tones
extends RefCounted
## Sounds made in code, no sound files: xylophone notes. Each note is a sum
## of the bar's partials (a wooden bar rings at its fundamental and at about
## 3.9 and 9.2 times it), each dying away at its own rate, after a short
## knock of the mallet. They're made once, the first time they're asked for.

const RATE := 22050
const LENGTH := 0.9  # Seconds.
## The C major scale from C5 up to C6, in semitones above C5.
const SCALE: PackedInt32Array = [0, 2, 4, 5, 7, 9, 11, 12]
const C5 := 523.25

static var _bars: Array[AudioStreamWAV] = []


## The note of bar `i` (0 = C5 ... 7 = C6).
static func bar(i: int) -> AudioStreamWAV:
	if _bars.is_empty():
		for k in SCALE.size():
			_bars.append(_make(C5 * pow(2.0, SCALE[k] / 12.0)))
	return _bars[clampi(i, 0, _bars.size() - 1)]


static func _make(f: float) -> AudioStreamWAV:
	var n := int(RATE * LENGTH)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f)
	var noise := 0.0
	for i in n:
		var t := float(i) / RATE
		var y := exp(-t * 5.5) * sin(TAU * f * t)
		y += 0.32 * exp(-t * 16.0) * sin(TAU * f * 3.93 * t + 0.7)
		y += 0.12 * exp(-t * 45.0) * sin(TAU * f * 9.2 * t + 1.9)
		# The mallet's knock: a few milliseconds of soft noise.
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.35)
		y += 0.5 * exp(-t * 420.0) * noise
		y *= minf(t / 0.002, 1.0)  # No click at the very start.
		y *= minf((LENGTH - t) / 0.05, 1.0)  # ...or the end.
		data.encode_s16(i * 2, int(clampf(y * 0.45, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
