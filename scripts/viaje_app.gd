extends Node
## Enlaza portada, mapa, relato y partida. Guarda los niveles superados.

const Partida := preload("res://scripts/partida.gd")
const Nivel := preload("res://scripts/nivel_editable.gd")
const Relato := preload("res://scripts/relato.gd")
const SAVE_PATH := "user://progreso.cfg"
const LEVELS: Array[PackedScene] = [
	preload("res://scenes/niveles/01-sendero.tscn"),
	preload("res://scenes/niveles/02-ruinas.tscn"),
	preload("res://scenes/niveles/03-garganta.tscn"),
	preload("res://scenes/niveles/04-gruas.tscn"),
	preload("res://scenes/niveles/05-arrecife.tscn"),
	preload("res://scenes/niveles/06-faro.tscn"),
]
const GAME := preload("res://scenes/partida.tscn")

@export var persist_progress := true

@onready var _menu = $Pantallas/Viaje
@onready var _story = $Pantallas/Historia
@onready var _sky: CanvasLayer = $CieloDelMenu

var cleared := 0
var selected := 0
var current_run: Partida
var _muted := false
var _pending := -1
var _prologue_seen := false


func _ready() -> void:
	_load_progress()
	_prologue_seen = cleared > 0
	selected = mini(cleared, LEVELS.size() - 1)
	_menu.map_requested.connect(_show_map)
	_menu.level_requested.connect(_launch)
	_menu.title_requested.connect(_show_title)
	_story.finished.connect(_on_story_finished)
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
	# cleared es el número de niveles terminados y también el índice del siguiente destino.
	if index < 0 or index >= LEVELS.size() or index > cleared or _pending >= 0 or is_instance_valid(current_run):
		return
	selected = index
	_menu.hide()
	_menu.process_mode = Node.PROCESS_MODE_DISABLED
	if index == 0 and not _prologue_seen:
		_prologue_seen = true
		_pending = index
		_sky.show()
		_sky.process_mode = Node.PROCESS_MODE_INHERIT
		_story.show_pages(Relato.PROLOGUE, "Prólogo · Nora")
		return
	_open_stage(index)


func _open_stage(index: int) -> void:
	# Cada entrada crea una partida nueva. El avance en el mapa pertenece a este nodo.
	_sky.hide()
	_sky.process_mode = Node.PROCESS_MODE_DISABLED
	var game: Partida = GAME.instantiate()
	var layout: Nivel = LEVELS[index].instantiate()
	if layout.chapter_intro.is_empty():
		layout.chapter_intro = Relato.CHAPTERS[index]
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
		if cleared == LEVELS.size():
			current_run.process_mode = Node.PROCESS_MODE_DISABLED
			get_node("/root/Musica").play_theme("menu")
			_story.show_pages(Relato.ENDING, "Epílogo")


func _on_story_finished() -> void:
	# El prólogo tiene un nivel pendiente. El epílogo devuelve el control a la victoria.
	if _pending >= 0:
		var index := _pending
		_pending = -1
		_open_stage(index)
	elif is_instance_valid(current_run):
		current_run.process_mode = Node.PROCESS_MODE_INHERIT
		current_run.focus_result()


func _on_mute_changed(muted: bool) -> void:
	_muted = muted


func _show_menu() -> void:
	# Portada y mapa son opacos. Este fondo solo se necesita detrás del prólogo.
	_sky.hide()
	_sky.process_mode = Node.PROCESS_MODE_DISABLED
	get_node("/root/Musica").play_theme("menu")
	_menu.process_mode = Node.PROCESS_MODE_INHERIT
	_menu.show()


func _load_progress() -> void:
	# Se valida el dato antes de convertirlo en un índice del mapa.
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
