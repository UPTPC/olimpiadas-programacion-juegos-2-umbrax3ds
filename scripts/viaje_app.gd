extends Node

const Partida := preload("res://scripts/partida.gd")
const Nivel := preload("res://scripts/nivel_editable.gd")
const SAVE_PATH := "user://progreso.cfg"
const LEVELS: Array[PackedScene] = [
	preload("res://scenes/niveles/01-sendero.tscn"),
	preload("res://scenes/niveles/02-ruinas.tscn"),
	preload("res://scenes/niveles/06-faro.tscn"),
]
const GAME := preload("res://scenes/partida.tscn")

@export var persist_progress := true

@onready var _menu = $Pantallas/Viaje
@onready var _sky: CanvasLayer = $CieloDelMenu

var cleared := 0
var selected := 0
var current_run: Partida
var _muted := false


func _ready() -> void:
	_load_progress()
	selected = mini(cleared, LEVELS.size() - 1)
	_menu.map_requested.connect(_show_map)
	_menu.level_requested.connect(_launch)
	_menu.title_requested.connect(_show_title)
	_show_title()


func _show_title() -> void:
	_show_menu()
	_menu.show_title()


func _show_map() -> void:
	if is_instance_valid(current_run):
		current_run.hide()
		current_run.process_mode = Node.PROCESS_MODE_DISABLED
		current_run.queue_free()
		current_run = null
	_show_menu()
	_menu.show_map(mini(cleared + 1, LEVELS.size()), cleared, selected)


func _launch(index: int) -> void:
	if index < 0 or index >= LEVELS.size() or index > cleared or is_instance_valid(current_run):
		return
	selected = index
	_menu.hide()
	_menu.process_mode = Node.PROCESS_MODE_DISABLED
	_sky.hide()
	var game: Partida = GAME.instantiate()
	var layout: Nivel = LEVELS[index].instantiate()
	game.add_child(layout)
	game.configure(layout, _muted)
	game.completed.connect(_on_completed.bind(index))
	game.map_requested.connect(_show_map)
	game.mute_changed.connect(_on_mute_changed)
	current_run = game
	add_child(game)


func _on_completed(index: int) -> void:
	if index == cleared:
		cleared += 1
		selected = mini(cleared, LEVELS.size() - 1)
		_save_progress()


func _on_mute_changed(muted: bool) -> void:
	_muted = muted


func _show_menu() -> void:
	_sky.show()
	_menu.process_mode = Node.PROCESS_MODE_INHERIT
	_menu.show()


func _load_progress() -> void:
	if not persist_progress or not FileAccess.file_exists(SAVE_PATH):
		return
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		var saved: Variant = config.get_value("viaje", "niveles_superados", 0)
		if saved is int:
			cleared = clampi(saved, 0, LEVELS.size())


func _save_progress() -> void:
	if persist_progress:
		var config := ConfigFile.new()
		config.set_value("viaje", "niveles_superados", cleared)
		config.save(SAVE_PATH)
