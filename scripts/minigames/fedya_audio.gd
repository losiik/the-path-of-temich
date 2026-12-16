extends RefCounted

# Короткие процедурные звуки мини-игры: звон шампура, щелчок поддувала,
# треск перед вспышкой, вспышка жира и шипение углей. Без внешних ассетов.

const SAMPLE_RATE := 22050


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var value := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		if value < 0:
			value += 65536
		data[i * 2] = value & 0xff
		data[i * 2 + 1] = (value >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func clink() -> AudioStreamWAV:
	var count := int(0.14 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 36.0)
		var value := sin(TAU * 1870.0 * t) * 0.5 + sin(TAU * 2630.0 * t) * 0.3 \
				+ sin(TAU * 990.0 * t) * 0.2
		samples[i] = value * env * 0.5
	return _wav(samples)


static func damper() -> AudioStreamWAV:
	var count := int(0.09 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 60.0)
		samples[i] = (sin(TAU * 190.0 * t) * 0.7 + sin(TAU * 420.0 * t) * 0.3) * env * 0.5
	return _wav(samples)


static func crackle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var count := int(0.6 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var burst := 0.0
	for i in count:
		if rng.randf() < 0.005:
			burst = rng.randf_range(0.6, 1.0)
		burst *= 0.994
		samples[i] = rng.randf_range(-1.0, 1.0) * burst * 0.55
	return _wav(samples)


static func fire() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var count := int(0.9 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.3, 0.9, t))
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.09)
		samples[i] = low * env * 0.85
	return _wav(samples)


static func sizzle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var count := int(1.2 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var previous := 0.0
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		var high := white - previous * 0.94
		previous = white
		var mod := 0.62 + 0.38 * sin(TAU * 5.3 * t) * sin(TAU * 1.7 * t + 1.2)
		samples[i] = high * 0.12 * mod
	return _wav(samples, true)
