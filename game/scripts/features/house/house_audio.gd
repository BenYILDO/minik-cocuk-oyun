extends RefCounted
## Tiny procedural audio for the house interior (no asset files): piano notes + a lullaby jingle.

const RATE := 22050
## C4 D4 E4 F4 G4 A4 B4
const PIANO_HZ: Array[float] = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88]

static var _piano: Array = []
static var _lullaby: AudioStreamWAV = null


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


## Adds a soft bell/piano-like note (sine + harmonics, exponential decay) into buf at start_s.
static func _note(buf: PackedFloat32Array, hz: float, start_s: float, dur_s: float, vol: float, decay: float) -> void:
	var s0 := int(start_s * RATE)
	var n := int(dur_s * RATE)
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var env := exp(-t * decay) * minf(t * 120.0, 1.0)
		var ph := TAU * hz * t
		var v := sin(ph) + 0.4 * sin(ph * 2.0) * exp(-t * decay * 1.5) + 0.15 * sin(ph * 3.0) * exp(-t * decay * 2.0)
		buf[idx] += v * env * vol


static func piano_note(i: int) -> AudioStreamWAV:
	if _piano.is_empty():
		for k in PIANO_HZ.size():
			var buf := PackedFloat32Array()
			buf.resize(int(1.1 * RATE))
			_note(buf, PIANO_HZ[k], 0.0, 1.1, 0.5, 3.2)
			_piano.append(_wav(buf))
	return _piano[clampi(i, 0, _piano.size() - 1)] as AudioStreamWAV


## ~4.5 s music-box lullaby.
static func lullaby() -> AudioStreamWAV:
	if _lullaby != null:
		return _lullaby
	var buf := PackedFloat32Array()
	buf.resize(int(5.0 * RATE))
	# C5 E5 G5 | E5 G5 A5 | G5 E5 D5 | C5
	var notes: Array = [
		[523.25, 0.0], [659.25, 0.5], [783.99, 1.0], [659.25, 1.5], [783.99, 2.0], [880.0, 2.5],
		[783.99, 3.0], [659.25, 3.5], [587.33, 4.0], [523.25, 4.4],
	]
	for nt in notes:
		_note(buf, nt[0], nt[1], 1.2, 0.28, 3.5)
		_note(buf, (nt[0] as float) * 0.5, nt[1], 1.2, 0.12, 4.0)
	_lullaby = _wav(buf)
	return _lullaby
