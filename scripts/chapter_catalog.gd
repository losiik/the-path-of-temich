extends RefCounted

const LOS_APARTMENT := &"los_apartment"
const SHPILKA := &"shpilka"
const ROACHES := &"roaches"
const PAKHRA_DRIVE := &"pakhra_drive"
const NIGHT_GARDEN := &"night_garden"
const GENA_HUNT := &"gena_hunt"
const DACHA := &"dacha"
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
		"standalone": true,
	},
	PAKHRA_DRIVE: {
		"title": "Поездка за Лосем",
		"cover_path": "res://assets/pakhra_drive/chapter_cover.png",
		"scene_path": "res://scenes/pakhra_drive.tscn",
		"standalone": true,
	},
	NIGHT_GARDEN: {
		"title": "Драка Тёмыча и Кота",
		"cover_path": "res://assets/ui/chapter_night_garden.png",
		"scene_path": "res://scenes/minigames/night_garden_fight.tscn",
		"standalone": true,
	},
	GENA_HUNT: {
		"title": "Перестрелка Гены и Тёмыча",
		"title_size": 19,
		"cover_path": "res://assets/ui/chapter_gena_hunt.png",
		"scene_path": "res://scenes/minigames/gena_hunt.tscn",
		"standalone": true,
	},
	DACHA: {
		"title": "Дача",
		"cover_path": "res://assets/ui/chapter_dacha.png",
		"scene_path": "res://scenes/dacha.tscn",
		"parallel_scenes": [
			"res://assets/dacha/player.scn",
			"res://scenes/dacha_grove.tscn",
			"res://assets/dacha/yard.glb",
		],
		"standalone": true,
	},
}


static func uses_story_save(chapter: StringName) -> bool:
	return CHAPTERS.has(chapter) and not CHAPTERS[chapter].get("standalone", false)
