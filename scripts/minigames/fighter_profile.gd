extends Resource

const REQUIRED_CLIPS := [
	&"idle", &"walk", &"jump", &"light", &"heavy", &"block", &"hit", &"knockdown",
]

@export var display_name := ""
@export var animations: SpriteFrames
@export var pixel_size := 0.0059
@export var sprite_offset := Vector2(0, 244)
## Texture resolution relative to the pixel coordinates used for the pivot and motion data.
@export var texture_scale := 1.0
@export var max_health := 100
@export var body_half_width := 0.42
@export var walk_speed := 2.45
@export var walk_cycle := Vector2i(12, 72)
## Metres per full contact-matched shuffle. Zero uses the original timed clip.
@export var walk_stride := 0.0
@export var jump_lift_pixels: PackedFloat32Array
@export var frame_ranges: Dictionary[StringName, Vector4i]
@export var light_reach := 1.24
@export var heavy_reach := 1.51


func is_playable() -> bool:
	if animations == null or max_health < 1:
		return false
	for clip in REQUIRED_CLIPS:
		if not animations.has_animation(clip) or animations.get_frame_count(clip) == 0:
			return false
	return true


func frames_for(clip: StringName) -> Vector4i:
	if frame_ranges.has(clip):
		return frame_ranges[clip]
	var last := animations.get_frame_count(clip) - 1
	return Vector4i(0, roundi(last * 0.26), roundi(last * 0.58), last)
