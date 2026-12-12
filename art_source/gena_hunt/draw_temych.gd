# Pixel master for res://assets/minigames/gena_hunt/temych.png.
# From the project root: godot --headless --script art_source/gena_hunt/draw_temych.gd
extends SceneTree

const OUT := "res://assets/minigames/gena_hunt/temych.png"
const SIZE := Vector2i(36, 34)
const COUNT := 29
const PALETTE := {
	"#": "0a0a20", "k": "322032", "b": "663338", "c": "9e5040",
	"t": "db7247", "s": "ffaa66", "p": "ffda94", "w": "fffbe0",
	"d": "2e2f50", "i": "50557d", "j": "838eb4", "l": "b7dafa",
	"r": "ac4f25", "o": "e98b21", "g": "ffc037", "y": "ffe58b", "a": "4cedff",
}

# The three-quarter view and the lower profile are drawn separately.
const HEAD := [
	"....######...",
	"..##ljjikk#..",
	".#jikkkkkkk#.",
	".#ikkbbkkbc#.",
	".#kbbccttsp#.",
	".#bcct##ssk#.",
	".#cttsww#s#s#",
	".#ctbsww#sw##",
	"..#tttssspst#",
	"...#bctssss#.",
	"....#bcckkt#.",
	".....######..",
]
const LOW_HEAD := [
	"...#######..",
	".##ljjikkk#.",
	"#ikkkkbbkb#.",
	"#bbccbtssp#.",
	"#ctts##ss#s#",
	".#bsww#sp#s#",
	".#tttstspss#",
	"..##bcttkk#.",
	"....######..",
]
const COAT := [
	"..########..",
	".#ljiiddd##.",
	".#idd###gi#.",
	"..##yo#ydi#.",
	".#rog#ogdg#.",
	".#rod#og#o#.",
	".#ro##a##g#.",
	".#rgo#ogdo#.",
	".#boo#ogjg#.",
	".#rggoor#or#",
	"..#########.",
]
const PACK := [
	".#####.",
	"#ljjid#",
	"#ji##d#",
	"#jdiii#",
	"#iygd##",
	"#igid##",
	"#ijidd#",
	"#idiid#",
	".#####.",
]
const LOW_COAT := [
	"...####ijii#.",
	".##ioo#iddid#",
	"#iidgg#ddddd#",
	"#ii#oo#iiii#.",
	"#jd#roo#ji#..",
	"#dd#oggggg#..",
	".#########...",
]
const LOW_PACK := [
	"...#####..",
	".##ljji##.",
	"#jiigdidd#",
	"#iidgigd#.",
	".#ddddid#.",
	"..######..",
]
const BOOT := [
	".###...",
	"#jic#..",
	"#dcoo#.",
	"#kbcoc#",
	".#####.",
]
const TOE_DOWN := [
	".###.",
	"#jc#.",
	"#do#.",
	"#bc#.",
	"#dkc#",
	".###.",
]
const GLOVE := [
	".##..",
	"#jit#",
	"#dss#",
	".#c#.",
	"..#..",
]

var page := Image.create(SIZE.x * COUNT, SIZE.y, false, Image.FORMAT_RGBA8)
var ink := {}
var cell: int


func _initialize() -> void:
	for key in PALETTE:
		ink[key] = Color(PALETTE[key])

	# Points in each pose: belt, face (top center), front elbow/hand,
	# back elbow/hand, front knee/ankle, back knee/ankle. Pose coordinates use the original 48 × 44 grid.
	# Idle
	pose(0, [0,28, 1,4, -5,25,-4,30, 7,24,9,28, -3,34,-5,41, 5,34,5,41])
	pose(1, [0,28, 1,3, -5,24,-4,29, 7,23,9,27, -3,34,-5,41, 5,34,5,41])
	# Run. Two beats span nine pixels on the compact grid.
	pose(2, [0,27, 5,3, 5,25,11,21, -6,21,-9,26, -6,33,-12,37, 7,32,10,40])
	pose(3, [0,29, 5,5, 1,27,8,26, -5,23,-7,29, -5,35,-12,32, 6,35,4,41])
	pose(4, [0,28, 5,4, -5,23,-4,29, 6,25,10,22, 6,32,0,37, 3,35,-2,41])
	pose(5, [0,27, 5,3, -6,21,-10,26, 6,25,11,21, 7,32,10,40, -6,33,-12,37])
	pose(6, [0,29, 5,5, -6,24,-8,30, 4,27,10,26, 6,35,4,41, -5,35,-12,32])
	pose(7, [0,28, 5,4, 3,25,8,22, -4,23,-3,28, 3,35,-2,41, 6,32,0,37])
	# Jump
	pose(8, [0,28, 4,3, -6,24,-10,28, 10,20,14,13, -5,34,-9,39, 8,30,7,37])
	pose(9, [0,27, 2,2, -7,20,-13,15, 10,15,12,8, -3,33,-10,31, 8,27,7,34])
	pose(10,[0,28, 2,4, -7,19,-13,12, 9,17,13,12, -3,34,-10,32, 8,29,7,36])
	pose(11,[0,28, 1,4, -7,19,-13,16, 9,19,14,16, -5,34,-9,39, 6,34,8,40])
	# Land
	pose(12,[-3,33, 6,11, -5,29,-10,34, 11,28,15,33, -5,37,-7,41, 6,34,6,41])
	pose(13,[-1,30, 3,7, -6,26,-8,32, 9,25,12,31, -4,35,-6,41, 5,34,6,41])
	# Dive
	pose(14,[-2,32, 6,10, -5,28,-10,33, 10,28,15,30, -6,36,-10,41, 6,35,4,41])
	pose(15,[-5,32, 11,17, 5,34,12,37, 11,32,18,33, -10,36,-17,38, 1,38,-6,41])
	pose(16,[-5,37, 11,25, 4,39,11,41, 12,38,19,39, -11,38,-19,39, -4,40,-11,41])
	# Prone
	pose(17,[-5,39, 12,29, 5,40,11,41, 12,40,20,41, -12,40,-18,41, -11,38,-17,38])
	pose(18,[-5,39, 12,28, 5,40,11,41, 12,40,20,41, -12,40,-18,41, -11,38,-17,38])
	# Get up
	pose(19,[-5,38, 10,23, 3,39,10,41, 12,37,16,41, -11,39,-18,41, -3,40,-10,41])
	pose(20,[-4,34, 8,16, 2,36,8,41, 11,34,14,40, -6,40,-13,41, 5,35,6,41])
	pose(21,[-2,31, 6,9, -4,28,-1,34, 10,28,12,33, -5,36,-9,41, 6,35,6,41])
	# Startle, hop and catch. No changes to the first 22 pose indices.
	pose(22,[0,30, -1,7, -9,26,-6,19, 8,25,11,19, -4,35,-6,41, 6,35,6,41])
	pose(23,[0,27, -3,3, -13,17,-15,11, 6,16,10,9, -5,33,-12,37, 7,32,12,38])
	pose(24,[0,26, -2,2, -13,15,-11,7, 7,13,9,5, -6,30,-12,34, 8,27,14,32])
	pose(25,[0,28, -1,4, -11,23,-16,18, 8,20,13,15, -5,35,-9,40, 6,34,10,39])
	pose(26,[-1,32, 3,10, -6,30,-12,31, 10,27,14,33, -6,36,-7,41, 6,36,7,41])
	# Low flinch for a dive. The silhouette stays down throughout.
	pose(27,[-5,38, 12,27, 4,41,9,39, 13,40,19,36, -12,39,-17,34, -12,40,-18,41])
	pose(28,[-5,39, 12,30, 5,41,11,41, 12,40,20,41, -11,39,-18,37, -11,40,-17,41])
	var err := page.save_png(OUT)
	if err != OK:
		push_error(error_string(err))
	quit(err)


func pixel(x: int, y: int, key: String) -> void:
	if y >= SIZE.y:
		return # Clip the soles at the common ground line.
	x += SIZE.x / 2
	assert(x >= 0 and x < SIZE.x and y >= 0 and y < SIZE.y, "Outside sprite %d at (%d,%d)" % [cell,x,y])
	page.set_pixel(cell * SIZE.x + x, y, ink[key])


func tile(at: Vector2i, rows: Array, flip := false, dark := false) -> void:
	for y in rows.size():
		var row: String = rows[y]
		if dark:
			row = row.replace("j","i").replace("l","j").replace("p","s").replace("g","o")
		for x in row.length():
			var key := row[x]
			if key != ".":
				pixel(at.x + (row.length() - 1 - x if flip else x), at.y + y, key)


func stroke(a: Vector2i, b: Vector2i, radius: int, key: String) -> void:
	var size := (b - a).abs()
	var length := maxi(1, maxi(size.x, size.y))
	for step in length + 1:
		var p := Vector2i(Vector2(a).lerp(b, float(step) / length).round())
		for y in range(-radius, radius+1):
			for x in range(-radius, radius+1):
				if radius == 0 or absi(x) + absi(y) < radius*2:
					pixel(p.x+x, p.y+y, key)


func pants(hip: Vector2i, knee: Vector2i, ankle: Vector2i, near: bool) -> void:
	stroke(hip, knee, 2, "#")
	stroke(knee, ankle, 2, "#")
	stroke(hip, knee, 1, "i" if near else "d")
	stroke(knee, ankle, 1, "d")
	if near:
		stroke(hip + Vector2i(1,0), knee + Vector2i(1,0), 0, "j")
	stroke(knee, ankle, 0, "i")
	tile(knee - Vector2i(1,1), ["#j#", "#id", ".d#"], false, not near)
	if ankle.x < knee.x - 3 and ankle.y < 31 and cell < 12:
		tile(ankle - Vector2i(2,2), TOE_DOWN, false, not near)
	else:
		tile(ankle - Vector2i(3,3), BOOT, ankle.x < -7 and cell >= 15, not near)


func sleeve(shoulder: Vector2i, elbow: Vector2i, fist: Vector2i, near: bool) -> void:
	stroke(shoulder, elbow, 2, "#")
	stroke(elbow, fist, 2, "#")
	stroke(shoulder, elbow, 1, "o" if near else "r")
	stroke(elbow, fist, 1, "i" if near else "d")
	var seam := Vector2i(Vector2(shoulder).lerp(elbow, 0.6).round())
	if near:
		stroke(shoulder, seam, 1, "g")
		stroke(elbow, fist, 0, "j")
	else:
		stroke(seam, elbow, 1, "o")
		stroke(elbow, fist, 0, "i")
	stroke(shoulder, shoulder, 1, "i" if near else "d")
	if near:
		stroke(shoulder + Vector2i(-1,-1), shoulder + Vector2i(1,-1), 0, "j")
		pixel(shoulder.x-1, shoulder.y-1, "l")
		pixel(seam.x, seam.y, "y")
	stroke(elbow, elbow, 1, "g" if near else "o")
	tile(fist - Vector2i(2,2), GLOVE, false, not near)


func face(at: Vector2i) -> void:
	var p := at - Vector2i(6,0)
	if cell in [17, 18, 27, 28]:
		tile(p, LOW_HEAD)
		if cell in [17, 28]:
			tile(p + Vector2i(5,5), ["kkk.ktt", "tstssst"])
		elif cell == 27:
			tile(p + Vector2i(5,4), ["ww#sw#s","ww#sw#s","sspsst"])
		return

	tile(p, HEAD)
	if cell in [23, 24, 25]:
		tile(p + Vector2i(5,4), ["skksskk","wwwssww","ww#wsw#","wwwwsww","tssspss"])
		tile(p + Vector2i(7,9), ["s###","c#k#"])
	elif cell in [8, 9, 10, 11, 15, 16]:
		tile(p + Vector2i(6,5), ["##sssk", "www#w#", "www#w#", "tsspss"])
		tile(p + Vector2i(8,9), ["s##", "c##"])
	elif cell in [12, 14, 22, 26]:
		tile(p + Vector2i(6,6), ["###s##","ttstps"])


func pose(index: int, coords: Array) -> void:
	cell = index
	var p: Array[Vector2i] = []
	for i in range(0, coords.size(), 2):
		# Snap the joints first. Draw each feature at native scale to avoid flicker.
		var joint := Vector2(coords[i], coords[i+1] - 44) * 0.75
		p.append(Vector2i(joint.round()) + Vector2i(0, SIZE.y))
	var hip := p[0]
	var head := p[1]
	var low := index in [15,16,17,18,19,27,28]
	var shoulder := head + Vector2i(-3, 13)
	if low:
		shoulder = Vector2i(2, hip.y - (1 if index in [17,18,27,28] else 2))
	pants(hip, p[8], p[9], false)
	sleeve(shoulder + Vector2i(4,0), p[4], p[5], false)
	pants(hip, p[6], p[7], true)
	if low:
		tile(shoulder - Vector2i(7,3), LOW_COAT)
		tile(shoulder - Vector2i(10,6), LOW_PACK)
	else:
		var top := head + Vector2i(-2,9)
		tile(top + Vector2i(-9,2), PACK)
		tile(top - Vector2i(5,0), COAT)
	face(head)
	sleeve(shoulder, p[2], p[3], true)
