# Godot source for the arcade bitmap font and the two shot cues.
# Run with godot --headless --script art_source/gena_hunt/make_arcade_assets.gd
extends SceneTree

const DIR := "res://assets/minigames/gena_hunt/"
const RATE := 22050
const GLYPHS := {
	"А":[14,17,17,31,17,17,17], "Б":[31,16,16,30,17,17,30],
	"Г":[31,16,16,16,16,16,16], "Д":[14,10,10,10,10,31,17],
	"Е":[31,16,16,30,16,16,31], "Ё":[10,0,31,16,30,16,31],
	"Ж":[21,21,21,14,21,21,21], "З":[14,17,1,6,1,17,14],
	"И":[17,17,19,21,25,17,17], "Й":[10,4,17,19,21,25,17],
	"К":[17,18,20,24,20,18,17], "Л":[15,9,9,9,9,9,17],
	"М":[17,27,21,21,17,17,17], "Н":[17,17,17,31,17,17,17],
	"О":[14,17,17,17,17,17,14], "П":[31,17,17,17,17,17,17],
	"Р":[30,17,17,30,16,16,16], "С":[14,17,16,16,16,17,14],
	"Т":[31,4,4,4,4,4,4], "Ч":[17,17,17,15,1,1,1],
	"Ъ":[24,8,8,14,9,9,14], "Ы":[17,17,17,25,21,21,25],
	"2":[14,17,1,2,4,8,31], " ":[0,0,0,0,0,0,0],
	"В":[30,17,17,30,17,17,30], "У":[17,17,17,15,1,1,14],
	"Ф":[4,14,21,21,21,14,4], "Х":[17,17,10,4,10,17,17],
	"Ц":[18,18,18,18,18,31,1], "Ш":[21,21,21,21,21,21,31],
	"Щ":[21,21,21,21,21,31,1], "Ь":[16,16,16,30,17,17,30],
	"Э":[14,17,1,7,1,17,14], "Ю":[18,21,21,29,21,21,18],
	"Я":[15,17,17,15,5,9,17], "R":[30,17,17,30,20,18,17],
	"E":[31,16,16,30,16,16,31], "S":[15,16,16,14,1,1,30],
	"C":[14,17,16,16,16,17,14], "P":[30,17,17,30,16,16,16],
	"0":[14,17,19,21,25,17,14], "1":[4,12,4,4,4,4,14],
	"3":[30,1,1,14,1,1,30], "4":[2,6,10,18,31,2,2],
	"5":[31,16,16,30,1,1,30], "6":[14,16,16,30,17,17,14],
	"7":[31,1,2,4,8,8,8], "8":[14,17,17,14,17,17,14],
	"9":[14,17,17,15,1,1,14], "!":[4,4,4,4,4,0,4],
	"/":[1,1,2,4,8,16,16], ":":[0,4,4,0,4,4,0],
	"-":[0,0,0,31,0,0,0], "+":[0,4,4,31,4,4,0],
}


func _initialize() -> void:
	font()
	cue(true)
	cue(false)
	quit()


func font() -> void:
	var image := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	var f := FileAccess.open(DIR + "yard_type.fnt", FileAccess.WRITE)
	f.store_line('info face="Yard" size=7 bold=0 italic=0 unicode=1 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1')
	f.store_line("common lineHeight=8 base=7 scaleW=128 scaleH=32 pages=1 packed=0")
	f.store_line('page id=0 file="yard_type.png"')
	f.store_line("chars count=%d" % GLYPHS.size())
	var i := 0
	for ch: String in GLYPHS:
		var col := i % 16 * 8
		var row := i / 16 * 8
		for y in 7:
			for x in 5:
				if GLYPHS[ch][y] & (16 >> x):
					image.set_pixel(col+x, row+y, Color.WHITE)
		f.store_line("char id=%d x=%d y=%d width=5 height=7 xoffset=0 yoffset=0 xadvance=6 page=0 chnl=15" % [ch.unicode_at(0), col, row])
		i += 1
	f.close()
	image.save_png(DIR + "yard_type.png")


# Short noise pulse followed by a rising or falling square-wave arpeggio.
func cue(hit: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 719
	var sounds := [523.25, 659.25, 1046.5] if hit else [392.0, 293.66, 196.0]
	var data := PackedByteArray()
	var samples := int(RATE * 0.30)
	data.resize(samples * 2)
	var phase := 0.0
	var noise := 0.0
	for i in samples:
		var t := float(i) / RATE
		if i % 3 == 0:
			noise = rng.randf_range(-1.0, 1.0)
		var pulse := noise * 0.48 * exp(-t * 58.0)
		if t < 0.056:
			phase += lerpf(640.0, 105.0, t / 0.056) / RATE
			pulse += 0.23 * signf(sin(phase * TAU)) * (1.0 - t / 0.056)
		else:
			var u := t - 0.056
			var n := mini(int(u / 0.06), 2)
			phase += float(sounds[n]) / RATE
			var length := 0.124 if n == 2 else 0.06
			var p := (u - n * 0.06) / length
			pulse += 0.14 * signf(sin(phase * TAU)) * minf(1.0, p * 16.0) * (1.0 - p)
		data.encode_s16(i * 2, roundi(pulse * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(DIR + ("shot_hit.wav" if hit else "shot_miss.wav"))
