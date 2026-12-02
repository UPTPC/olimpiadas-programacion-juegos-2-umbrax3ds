extends Node2D
## Prueba inicial de movimiento y colisiones en un escenario lateral.

const Level := preload("res://scripts/level_data.gd")
const Player := preload("res://scripts/player.gd")
const Terrain := preload("res://scripts/terrain.gd")

var _player: Player
var _camera := Camera2D.new()

func _ready() -> void:
	var ground := Terrain.new()
	ground.patches = Level.TERRAIN
	ground.spikes = []
	add_child(ground)
	_player = Player.new()
	_player.position = Level.SPAWN
	_player.active = true
	_player.died.connect(_reset)
	add_child(_player)
	add_child(_camera)
	_camera.make_current()

func _process(delta: float) -> void:
	var center := get_viewport_rect().size * 0.5
	var target := clampf(_player.position.x + 110.0, center.x, Level.WORLD_WIDTH - center.x)
	_camera.position = Vector2(lerpf(_camera.position.x, target, 1.0 - exp(-8.0 * delta)), center.y)
	if _player.position.y > 740.0 or Input.is_action_just_pressed(&"restart_game"):
		_reset()

func _reset() -> void:
	_player.reset_at(Level.SPAWN)
