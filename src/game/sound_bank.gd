class_name SoundBank
extends RefCounted
## Geçici sesler: dosya yerine açılışta hesaplanır (ASSETS_TODO.md). Sonuç her açılışta aynıdır.

const RATE := 22050


static func build() -> Dictionary[StringName, AudioStreamWAV]:
	return {
		&"swing": _render(0.24, func(t: float, n: float) -> float: return n * sin(PI * t / 0.24) ** 2 * 0.5, 0.22),
		&"swing_heavy": _render(0.36, func(t: float, n: float) -> float: return n * sin(PI * t / 0.36) ** 2 * 0.9, 0.1),
		&"hit": _render(0.22, func(t: float, n: float) -> float: return (n * exp(-t * 45.0) + sin(TAU * 95.0 * t * (1.0 - t)) * exp(-t * 18.0)) * 0.8, 0.45),
		&"hit_heavy": _render(0.42, func(t: float, n: float) -> float: return (n * exp(-t * 26.0) + sin(TAU * 62.0 * t * (1.0 - t * 0.6)) * exp(-t * 9.0) * 1.2) * 0.9, 0.35),
		&"critical": _render(0.3, func(t: float, n: float) -> float: return n * exp(-t * 60.0) * 0.9 + sin(TAU * 190.0 * t) * exp(-t * 22.0) * 0.5, 0.8),
		&"block": _render(0.32, func(t: float, n: float) -> float: return n * exp(-t * 70.0) * 0.6 + (_tone(t, 520.0) + _tone(t, 787.0)) * exp(-t * 20.0) * 0.28, 0.7),
		&"parry": _render(0.8, func(t: float, n: float) -> float: return n * exp(-t * 90.0) * 0.6 + _ring(t) * 0.3, 0.9),
		&"wall": _render(0.2, func(t: float, n: float) -> float: return n * exp(-t * 50.0) * 0.6 + _tone(t, 930.0) * exp(-t * 30.0) * 0.35, 0.8),
		&"stagger": _render(0.4, func(t: float, n: float) -> float: return sin(TAU * (120.0 - 110.0 * t) * t) * exp(-t * 8.0) * 0.8 + n * exp(-t * 14.0) * 0.2, 0.15),
		&"dodge": _render(0.28, func(t: float, n: float) -> float: return n * sin(PI * t / 0.28) * 0.45, 0.08),
		&"step": _render(0.1, func(t: float, n: float) -> float: return n * exp(-t * 55.0) * 0.5, 0.12),
		&"down": _render(0.6, func(t: float, n: float) -> float: return sin(TAU * 48.0 * t) * exp(-t * 7.0) + n * exp(-t * 12.0) * 0.4, 0.2),
		&"charge": _render(0.35, func(t: float, n: float) -> float: return (_tone(t, 180.0 + 260.0 * t) * 0.35 + n * 0.12) * sin(PI * t / 0.35), 0.3),
		&"cast": _render(0.4, func(t: float, n: float) -> float: return (_tone(t, 420.0 - 380.0 * t) * 0.45 + n * 0.45) * exp(-t * 9.0), 0.35),
		&"shot": _render(0.2, func(t: float, n: float) -> float: return _tone(t, 210.0) * exp(-t * 40.0) * 0.7 + n * exp(-t * 25.0) * 0.35, 0.5),
		&"heal": _render(0.4, func(t: float, _n: float) -> float: return (_tone(t, 660.0) + _tone(t, 990.0) * 0.5) * sin(PI * t / 0.4) * 0.2, 1.0),
		# Vurulanın iniltisi; ses seti perdesini değiştirir (B8).
		&"grunt": _render(0.26, func(t: float, n: float) -> float: return (_tone(t, 150.0 - 90.0 * t) + _tone(t, 300.0 - 180.0 * t) * 0.6 + _tone(t, 610.0 - 300.0 * t) * 0.3 + n * 0.25) * sin(PI * minf(1.0, t / 0.26)) ** 0.7 * exp(-t * 7.0) * 0.5, 0.3),
		&"denied": _render(0.12, func(t: float, _n: float) -> float: return sin(TAU * 140.0 * t) * exp(-t * 25.0) * 0.4, 1.0),
	}


## Rüzgârın ve yağmurun kesintisiz döngüsü; sonu başına karışır.
static func loop(seconds: float, smoothing: float, sway: float) -> AudioStreamWAV:
	var noise := RandomNumberGenerator.new()
	noise.seed = 11
	var count := int(seconds * RATE)
	var fade := RATE / 2
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var level := 0.0
	for i in raw.size():
		level = lerpf(level, noise.randf_range(-1.0, 1.0), smoothing)
		raw[i] = level / sqrt(smoothing) * 0.4 * (1.0 - sway * (0.5 + 0.5 * sin(TAU * 2.0 * i / count)))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var share := minf(1.0, float(i) / fade)
		var sample := raw[i] * share + (raw[count + i] * (1.0 - share) if i < fade else 0.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	stream.data = data
	return stream


static func _tone(t: float, frequency: float) -> float:
	return sin(TAU * frequency * t)


## Parry'nin uzun çınlaması.
static func _ring(t: float) -> float:
	return (_tone(t, 1480.0) + _tone(t, 2217.0) * 0.7 + _tone(t, 3390.0) * 0.4) * exp(-t * 6.5)


## shape(saniye, gürültü) örneği verir; smoothing gürültünün parlaklığıdır (0 boğuk, 1 keskin).
static func _render(seconds: float, shape: Callable, smoothing: float) -> AudioStreamWAV:
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var level := 0.0
	var gain := 1.0 / sqrt(smoothing)
	for i in count:
		level = lerpf(level, noise.randf_range(-1.0, 1.0), smoothing)
		var end_fade := minf(1.0, float(count - i) / 200.0)
		var sample: float = shape.call(float(i) / RATE, level * gain) * end_fade
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
