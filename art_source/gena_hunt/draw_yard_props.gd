# Run from the project root with godot --headless --script art_source/gena_hunt/draw_yard_props.gd
extends SceneTree

const DIR := "res://assets/minigames/gena_hunt/"
const COLORS := {
	"#": "080b1c", "k": "301e30", "b": "66313b", "c": "9e4931",
	"o": "d37332", "p": "ffa94c", "y": "ffe694", "w": "fff9d6",
	"i": "464062", "m": "766c92", "s": "aba8cd", "l": "c1e3ff",
	"x": "071c22", "d": "0d382d", "g": "125332", "f": "277c36",
	"a": "67ac25", "h": "b1dc3a", "u": "4c161e", "r": "b32e34", "v": "ff4d32",
}
const BARREL := [
	"...##########...",
	".##syypppppos##.",
	".#lppoccbcoocs#.",
	".#imssllsssmmk#.",
	".#p#########bb#.",
	"#bypcoocoooccbk#",
	"#bppccocooocbck#",
	"#slssssssmmmiii#",
	"#swiimmsmmiimki#",
	"#bi#########ikk#",
	"#opocooocccobck#",
	"#oppcooococcbck#",
	"#opccopocooobbk#",
	"#sllssssmmmmiim#",
	"#mwiimmsimiikik#",
	".#c#########kk#.",
	".#opcoocooobbc#.",
	"..#bbcbccbbkk#..",
	"...##########...",
]

# A leaf cluster spans several larger masses. Positions are fixed so the
# baked foreground has the same outline on every import.
const LEAVES := [
	"....hhh...aa....",
	"..ahhhh..aaaa...",
	".ahhaaaaaaaa.ff.",
	".aaaaaaffaaffff.",
	"faaffaafffffffgf",
	"fffffffffffgffgg",
	".ffffggffgggggg.",
	".gggggggfgdgddg.",
	"..ggddggggddd...",
	"....d..dd..d....",
]
const APPLE := [
	"....#ha",
	"..###g.",
	".#vvvr#",
	"#vyvvrr",
	"#vvvrur",
	".#rrru#",
	"..####.",
]

var canvas: Image
var palette := {}


func _initialize() -> void:
	for key in COLORS:
		palette[key] = Color(COLORS[key])
	canvas = Image.create(16, 19, false, Image.FORMAT_RGBA8)
	stamp(0, 0, BARREL)
	var err := canvas.save_png(DIR + "barrel.png")
	if err == OK:
		canvas = Image.create(81, 122, false, Image.FORMAT_RGBA8)
		tree()
		err = canvas.save_png(DIR + "apple_tree.png")
	if err != OK:
		push_error(error_string(err))
	quit(err)


func stamp(x: int, y: int, rows: Array, flip := false, shade := false) -> void:
	for j in rows.size():
		var row: String = rows[j]
		if shade:
			row = row.replace("g", "d").replace("f", "g").replace("a", "f").replace("h", "a")
		for i in row.length():
			if row[i] != ".":
				canvas.set_pixel(x + (row.length()-1-i if flip else i), y+j, palette[row[i]])


func branch(path: Array, radius: int, color: String, shift := 0) -> void:
	for i in range(2, path.size(), 2):
		var start := Vector2(path[i-2], path[i-1])
		var stop := Vector2(path[i], path[i+1])
		var steps := ceili((stop-start).length())
		for j in steps + 1:
			var anchor := Vector2i(start.lerp(stop, float(j) / steps).round())
			for dx in range(-radius, radius+1):
				for dy in range(-radius, radius+1):
					if dx*dx + dy*dy <= radius*radius + 1:
						canvas.set_pixel(anchor.x + dx + shift, anchor.y + dy, palette[color])


func tree() -> void:
	# Leave the space below the fork open even at the top of a jump.
	var boughs := [
		[38,45, 33,37, 22,34, 18,27, 8,25],
		[38,45, 42,33, 39,24, 42,14],
		[39,43, 50,36, 62,32, 68,24],
		[28,36, 29,33, 24,21],
		[47,38, 53,32, 53,25],
	]
	for path in boughs:
		branch(path, 2, "#")
		branch(path, 1, "b")
		branch(path, 0, "o", -1)
	# Hand-placed contours and highlights keep the narrow trunk legible.
	for y in range(40, 118):
		var x := 37
		if y < 54:
			x -= 1
		elif y < 76:
			x += 1
		elif y < 84:
			x += 2
		elif y > 99:
			x -= 1
		var row := "#ocbbk#"
		if y < 57 or y in [70,71,77,78,79,80,81,106,107]:
			row = "#cbbki#"
		elif y in [60,61,83,84,86,87,88,113,114]:
			row = "#pocbk#"
		elif (y / 5) % 2 == 0:
			row = "#ocbki#"
		if y < 64:
			row = "#ocbk#" if y > 51 else "#cbki#"
		stamp(x, y, [row])
	stamp(38, 63, [".cbbk", "cocbk", "ob#kb", "cb#bb", "bocc.", ".bbk."])
	stamp(36, 93, [".cobk", ".pckb", ".ob#k", ".cb#b", ".ccb.", "..bc."])
	stamp(30, 111, [
		".....#pocbbkk#......",
		".....#occbkbk#......",
		"....#ooccbkbki#.....",
		"....#poccbkbkk#.....",
		"...#poocbkkbbki#....",
		"..#oocbckbkbcbkk#...",
		".#ocbbkbbk#kkbbki##.",
		"##bbkk#k####x#kkkkk#",
		".###d#####dgxx#####.",
		"..fgdgddgggdddgdf...",
		"......gddggd........",
	])

	var clumps := [
		[8,17,1],[17,14,0],[32,9,0],[41,11,0],[54,14,1],[62,21,1],
		[3,24,0],[11,28,1],[22,24,0],[30,26,1],[40,24,0],[49,27,1],[60,26,0],
		[16,20,0],[28,17,1],[45,19,1],[55,17,0],
		[5,19,0],[11,15,0],[19,12,1],[27,8,0],[34,3,0],[46,7,1],[55,12,1],
		[4,21,1],[17,19,1],[32,14,0],[27,22,0],[43,15,0],[47,23,1],[60,20,0],
	]
	for i in clumps.size():
		var cluster: Array = clumps[i]
		var dark := i < 17
		stamp(cluster[0], cluster[1], LEAVES, cluster[2] == 1, dark)
	# A dark border follows the exact silhouette, including open gaps.
	var leaves := canvas.duplicate() as Image
	for y in range(1, 39):
		for x in range(1, 80):
			if leaves.get_pixel(x,y).a > 0.0:
				continue
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if leaves.get_pixel(x+d.x, y+d.y).a > 0.0:
					canvas.set_pixel(x,y, palette["#"])
					break
	for p in [Vector2i(10,24), Vector2i(28,15), Vector2i(35,24), Vector2i(48,12), Vector2i(57,23)]:
		stamp(p.x, p.y, APPLE)
