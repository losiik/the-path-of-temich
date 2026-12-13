extends RefCounted

const LOS_APARTMENT := &"los_apartment"
const SHPILKA := &"shpilka"
const ROACHES := &"roaches"
const PAKHRA_DRIVE := &"pakhra_drive"
const FIRST_CHAPTER := LOS_APARTMENT

const CHAPTERS := {
	LOS_APARTMENT: {
		"title": "Хата Лося",
		"cover_path": "res://assets/ui/chapter_los_apartment.png",
		"scene_path": "res://scenes/apartment_73_3.tscn",
	},
	SHPILKA: {
		"title": "Шпилька",
		"cover_path": "res://assets/ui/chapter_shpilka.png",
		"scene_path": "res://scenes/shpilka.tscn",
	},
	ROACHES: {
		"title": "Тараканы",
		"cover_path": "res://assets/roach_game/chapter_cover.png",
		"scene_path": "res://scenes/roach_game.tscn",
		"standalone_round": true,
	},
	PAKHRA_DRIVE: {
		"title": "Поездка за Лосем",
		"cover_path": "res://assets/pakhra_drive/chapter_cover.png",
		"scene_path": "res://scenes/pakhra_drive.tscn",
		"standalone_round": true,
	},
}
