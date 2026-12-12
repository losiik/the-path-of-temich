# Bake 1:1 pixel animation and the foreground trunk from the approved sheets.
# godot --headless --script art_source/gena_hunt/make_dacha_frames.gd
extends SceneTree

const SOURCE := "res://assets/minigames/gena_hunt/dacha_summer/"
const DEST := SOURCE + "game/"
const FRAMES := 16
const BREEZE := [0, 0, 1, 2, 3, 3, 2, 1, 0, 0, -1, -2, -2, -1, 0, 0]
# Each row sets the height of nine columns of the fire, from left to right.
const FLAME := [
	[3, 5, 4, 6, 10, 9, 4, 5, 3],
	[3, 4, 3, 7, 9, 10, 5, 4, 2],
	[2, 3, 5, 7, 8, 6, 5, 3, 3],
	[2, 5, 6, 9, 7, 5, 3, 4, 2],
	[3, 4, 5, 10, 8, 6, 4, 6, 3],
	[2, 3, 6, 8, 9, 5, 3, 5, 3],
	[3, 4, 7, 6, 8, 7, 4, 3, 2],
	[2, 5, 5, 6, 7, 9, 6, 4, 2],
	[3, 6, 4, 7, 9, 10, 7, 4, 3],
	[3, 4, 3, 6, 10, 8, 5, 3, 2],
	[2, 3, 5, 8, 8, 6, 4, 3, 2],
	[2, 4, 5, 7, 9, 7, 4, 5, 3],
]

var _error := OK


func _initialize() -> void:
	_error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	if _error == OK:
		grass()
		# Each patch has a fixed base. Only the exposed tips change frames.
		# The horizon stops moving above the first row of neighbouring roofs.
		branches("horizon", [Rect2i(83, 4, 11, 10), Rect2i(151, 6, 10, 9),
				Rect2i(162, 9, 11, 6), Rect2i(245, 0, 14, 16), Rect2i(274, 5, 12, 12)])
		branches("grove", [Rect2i(2, 5, 15, 8), Rect2i(16, 0, 17, 10), Rect2i(42, 3, 16, 9)])
		branches("conifers", [Rect2i(6, 8, 12, 16), Rect2i(17, 3, 14, 19), Rect2i(36, 0, 20, 20)])
		branches("birch", [Rect2i(2, 4, 14, 9), Rect2i(12, 11, 19, 20),
				Rect2i(25, 27, 15, 19), Rect2i(34, 45, 17, 27), Rect2i(52, 48, 16, 24)], true)
		branches("pine_crown", [Rect2i(1, 4, 27, 17), Rect2i(6, 34, 27, 14),
				Rect2i(1, 55, 22, 17), Rect2i(111, 32, 33, 23), Rect2i(147, 15, 22, 17),
				Rect2i(114, 63, 23, 18)], true)
		fire()
		foreground()
	quit(_error)


func read(id: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + id + ".png"))
	im.convert(Image.FORMAT_RGBA8)
	return im


func write(id: String, image: Image) -> void:
	var result := image.save_png(DEST + id + ".png")
	if result != OK:
		_error = result
		push_error("%s: %s" % [id, error_string(result)])


func grass() -> void:
	var src := read("grass")
	var fringe := Image.create(320, 25 * FRAMES, false, Image.FORMAT_RGBA8)
	var field := Image.create(320, 11 * FRAMES, false, Image.FORMAT_RGBA8)
	for frame in FRAMES:
		for x in 320:
			# Short tufts and the tall tuft at the right edge bend from their roots.
			var tall := x >= 282
			var height := 24 if tall else 11
			var delay := floori(x / 23.0)
			var bend: int = BREEZE[posmod(frame - delay, FRAMES)]
			for y in range(24 - height, 25):
				var shift := roundi(bend * 0.65 * pow((24.0 - y) / height, 1.6))
				var color := src.get_pixel(clampi(x - shift, 0, 319), y)
				fringe.set_pixel(x, frame * 25 + y, color)
			# Leave the runner's baseline at y=152 clear of the HUD version.
			for row in 11:
				var sy := roundi(lerpf(0.0, 22.0, row / 10.0)) if tall else 13 + row
				field.set_pixel(x, frame * 11 + row, fringe.get_pixel(x, frame * 25 + sy))
	write("grass", fringe)
	write("grass_field", field)


func branches(id: String, patches: Array[Rect2i], hanging := false) -> void:
	var src := read(id)
	var size := src.get_size()
	var sheet := Image.create(size.x, size.y * FRAMES, false, Image.FORMAT_RGBA8)
	for frame in FRAMES:
		var offset := Vector2i(0, frame * size.y)
		sheet.blit_rect(src, Rect2i(Vector2i.ZERO, size), offset)
		for index in patches.size():
			var patch := patches[index]
			var bend: int = BREEZE[posmod(frame - 3 * index, FRAMES)]
			for y in range(patch.position.y, patch.end.y):
				var weight := float(y - patch.position.y) / (patch.size.y - 1)
				if not hanging:
					weight = 1.0 - weight
				var step := roundi(0.45 * weight * bend)
				if step == 0:
					continue
				for x in range(patch.position.x + 1, patch.end.x - 1):
					sheet.set_pixel(x, offset.y + y, src.get_pixel(x - step, y))
	write(id, sheet)


func fire() -> void:
	var sheet := Image.create(15, 22 * FLAME.size(), false, Image.FORMAT_RGBA8)
	for frame in FLAME.size():
		var base := frame * 22 + 20
		for i in 9:
			var height: int = FLAME[frame][i]
			sheet.fill_rect(Rect2i(i + 2, base - height, 3, height + 1), Color("250f1a"))
		for i in 9:
			var height: int = FLAME[frame][i]
			sheet.fill_rect(Rect2i(i + 3, base - height + 1, 1, height), Color("ff7712"))
			var core := maxi(0, height - 2 - absi(i - 4) / 2)
			if core > 0:
				sheet.fill_rect(Rect2i(i + 3, base - core + 1, 1, core), Color("ffc51a"))
			if core > 3:
				sheet.fill_rect(Rect2i(i + 3, base - core + 4, 1, core - 3), Color("fff582"))
		# Single-pixel sparks with an empty interval between successive embers.
		if frame < 8:
			var drift: int = [0, 1, 1, 2, 2, 2, 3, 4][frame]
			var spark := Color("ffe678") if frame < 3 else Color("ff8125", (8 - frame) / 6.0)
			sheet.set_pixel(7 + drift, base - 11 - frame, spark)
	write("flame", sheet)


func foreground() -> void:
	# Continue the trunk through the lower branches. The runner passes in front
	# of the needles and behind this solid strip, even at the top of a jump.
	var stem := Image.create(16, 92, false, Image.FORMAT_RGBA8)
	var crown := read("pine_crown")
	stem.blit_rect(crown, Rect2i(75, 65, 7, 27), Vector2i(5, 0))

	# Follow the curve of the bark. Keep the two dark edge pixels as the trunk
	# narrows below the crown, and the original spread of the grass at its foot.
	var trunk := read("pine_trunk")
	for row in 65:
		var y := floori(row * trunk.get_height() / 65.0)
		var left := 6 if trunk.get_pixel(6, y).a > 0.5 else 7
		for x in 7:
			var source_x := roundi(lerpf(left, 15, x / 6.0))
			stem.set_pixel(x + 5, row + 27, trunk.get_pixel(source_x, y))
		if row >= 58:
			for x in 16:
				if x < 5 or x > 11:
					stem.set_pixel(x, row + 27, trunk.get_pixel(roundi(x * 1.4), y))
	write("trunk", stem)
