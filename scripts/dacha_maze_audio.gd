extends RefCounted

enum Cue { KEYS, BELL, STONE, SCARE, SOB, SWITCH, LOCKER, ENGINE }

const WATER: Array[AudioStream] = [
	preload("res://assets/dacha/maze_sfx/water_1.res"),
	preload("res://assets/dacha/maze_sfx/water_2.res"),
	preload("res://assets/dacha/maze_sfx/water_3.res"),
	preload("res://assets/dacha/maze_sfx/water_4.res"),
	preload("res://assets/dacha/maze_sfx/water_5.res"),
]
const TRAP_SNAP := preload("res://assets/dacha/maze_sfx/trap_snap.res")


static func make(cue: Cue) -> AudioStreamWAV:
	const RATE := 16000
	var duration: float = [0.21, 1.65, 0.23, 0.48, 0.95, 0.48, 0.42, 2.0][cue]
	var count := roundi(duration * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 7341 + cue
	var smooth := 0.0
	for i in count:
		var t := float(i) / RATE
		var value := noise.randf_range(-1.0, 1.0)
		smooth = lerpf(smooth, value, 0.13)
		var envelope := minf(1.0, t * 90.0) * pow(1.0 - t / duration, 1.4)
		match cue:
			Cue.KEYS:
				var jingle := exp(-fmod(t, 0.066) * 55.0)
				value = jingle * (0.32 * sin(TAU * 1510.0 * t) + 0.25 * sin(TAU * 2169.0 * t) + 0.08 * value)
			Cue.BELL:
				value = (0.46 * sin(TAU * 231.0 * t) + 0.30 * sin(TAU * 475.0 * t)
					+ 0.14 * sin(TAU * 702.0 * t) * exp(-t * 5.0)) * exp(-t * 1.3)
			Cue.STONE:
				value = 0.70 * smooth + 0.28 * sin(TAU * (83.0 - t * 121.0) * t) * exp(-t * 16.0)
			Cue.SCARE:
				value = 0.38 * sin(TAU * (83.0 - t * 33.0) * t) + 0.26 * sin(TAU * (135.0 + t * 37.0) * t) + 0.25 * smooth
			Cue.SOB:
				var gasps := exp(-pow((t - 0.19) * 11.0, 2)) + 0.85 * exp(-pow((t - 0.53) * 8.0, 2))
				var throat := sin(TAU * t * 112.0 + sin(TAU * t * 7.0) * 2.8)
				value = gasps * (smooth * 0.69 + value * 0.22 + throat * 0.24)
			Cue.SWITCH:
				var kick := exp(-t * 74.0) + 0.72 * exp(-pow((t - 0.23) * 83.0, 2))
				value = kick * (0.50 * value + 0.37 * sin(TAU * 341.0 * t)) + 0.2 * smooth
			Cue.LOCKER:
				var scrape := sin(TAU * (200.0 * t + 85.0 * t * t) + sin(TAU * 21.0 * t))
				value = (0.25 * scrape + 0.61 * smooth) * (0.65 + 0.35 * sin(TAU * 6.0 * t))
			Cue.ENGINE:
				var spin := TAU * (41.0 * t + 0.05 * sin(TAU * 3.0 * t))
				value = (0.29 * sin(spin) + 0.12 * sin(2.0 * spin) + 0.07 * sin(5.0 * spin))
				envelope = 0.73 + 0.17 * cos(TAU * 6.0 * t)
		data.encode_s16(i * 2, roundi(clampf(value * envelope, -1.0, 1.0) * 27000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if cue == Cue.ENGINE:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
