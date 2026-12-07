extends Control

const COINS := 74
var _coins: Array[Vector4] = []
var _tracks: Array[Vector3] = []
var _elapsed := 0.0


func start(random: RandomNumberGenerator) -> void:
	_coins.clear()
	_tracks.clear()
	for i in COINS:
		var diameter := random.randf_range(9, 24)
		var edge := maxf(0, minf(50, size.x * .10) - diameter)
		var x := random.randf_range(0, edge)
		var end := clampf(x + random.randf_range(-13.5, 13.5), 0, edge)
		if random.randi_range(0, 1) == 0:
			x = size.x - diameter - x
			end = size.x - diameter - end
		_coins.append(Vector4(x, end, diameter, random.randf_range(0, 3.8)))
		_tracks.append(Vector3(random.randf_range(1.15, 2), random.randf_range(.09, .26), size.y))
	advance(0)
	show()


func advance(elapsed: float) -> void:
	_elapsed = elapsed
	queue_redraw()


func _draw() -> void:
	for i in _coins.size():
		var coin := _coins[i]
		var track := _tracks[i]
		var age := _elapsed - coin.w
		if age < 0 or age > track.x:
			continue
		var t := age / track.x
		var radius := coin.z * .5
		var x := lerpf(coin.x, coin.y, t) + radius
		var y := -radius + (track.z + coin.z * 2) * t * t
		var flip := pingpong(age / track.y, 1.0)
		draw_set_transform(Vector2(x, y), 0, Vector2(lerpf(.19, 1, flip), 1))
		draw_circle(Vector2.ZERO, radius, Color("ffe7a2"), true, -1.0, true)
		draw_circle(Vector2.ZERO, radius - 1.5, Color("d98d3e"), true, -1.0, true)
		draw_circle(Vector2.ZERO, radius * .55, Color("ffd373"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
