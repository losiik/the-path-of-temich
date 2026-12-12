extends Control

signal chapter_selected(chapter: StringName)
signal back_pressed

const Chapters := preload("res://scripts/chapter_catalog.gd")
const CARD := preload("res://scenes/ui/chapter_card.tscn")

@onready var _cards: HFlowContainer = %Cards
@onready var _back: Button = %Back
@onready var _status: Label = %ChapterStatus


func _ready() -> void:
	_back.pressed.connect(func() -> void: back_pressed.emit())
	for chapter: StringName in Chapters.CHAPTERS:
		var info: Dictionary = Chapters.CHAPTERS[chapter]
		var card := CARD.instantiate() as Button
		var cover := card.get_node("%Cover") as TextureRect
		var title := card.get_node("%Title") as Label
		cover.texture = load(info["cover_path"]) as Texture2D
		title.text = info["title"]
		if info.has("title_size"):
			title.add_theme_font_size_override(&"font_size", info["title_size"])
		card.accessibility_name = title.text
		card.pressed.connect(chapter_selected.emit.bind(chapter))
		_cards.add_child(card)


func focus_first_card() -> void:
	if _cards.get_child_count() == 0:
		_back.grab_focus()
	else:
		(_cards.get_child(0) as Button).grab_focus()


func set_loading(loading: bool) -> void:
	_back.disabled = loading
	for card: Button in _cards.get_children():
		card.disabled = loading


func set_status(message: String) -> void:
	_status.text = message
