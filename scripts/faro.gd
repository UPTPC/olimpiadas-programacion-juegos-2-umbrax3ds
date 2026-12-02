extends Node2D

const Stage := preload("res://scripts/level_data.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Backdrop := preload("res://scripts/backdrop.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Lights := preload("res://scripts/lights.gd")
const Interface := preload("res://scripts/interface.gd")
const Sound := preload("res://scripts/sound.gd")

const VIEW_CENTER := Vector2(576, 324)
const FALL_BOUNDARY := 738.0
const LIGHT_RADIUS := 24.0

enum Mode { TITLE, PLAY, PAUSE, VICTORY }

var mode := Mode.TITLE
var player: Player
var enemies: Array[Enemy] = []
var collected: Dictionary = {}
var checkpoint_reached := false
var deaths := 0
var elapsed := 0.0

var _camera: Camera2D
var _backdrop: Backdrop
var _lights: Lights
var _ui: Interface
var _sound: Sound
var _hazards: Array[Rect2] = []
var _muted := false
var _seen_enemy_hint := false


func _ready() -> void:
	process_physics_priority = 10
	var sky := CanvasLayer.new()
	sky.name = "Cielo"
	sky.layer = -10
	add_child(sky)
	_backdrop = Backdrop.new()
	sky.add_child(_backdrop)

	var terrain := Terrain.new()
	terrain.name = "Terreno"
	terrain.patches = Stage.TERRAIN
	terrain.spikes = Stage.SPIKES
	add_child(terrain)
	for spikes in Stage.SPIKES:
		var top := Vector2(spikes.position * Terrain.CELL) + Vector2(5, Terrain.CELL - 19)
		var size := Vector2(spikes.size.x * Terrain.CELL - 10, 19)
		_hazards.append(Rect2(top, size))

	_lights = Lights.new()
	_lights.name = "LucesDelBosque"
	_lights.checkpoint = Stage.CHECKPOINT
	_lights.goal = Stage.GOAL
	_lights.campsite = Vector2(189, Stage.SPAWN.y + 20.0)
	_lights.found = collected
	for tile in Stage.LIGHTS:
		_lights.locations.append(Vector2(tile * Terrain.CELL) + Vector2.ONE * (Terrain.CELL * 0.5))
	add_child(_lights)

	for spawn in Stage.ENEMIES:
		var enemy := Enemy.new()
		enemy.name = "Sombra%d" % (enemies.size() + 1)
		enemy.position = Vector2(spawn.x, spawn.y)
		enemy.patrol_left = spawn.x - spawn.z
		enemy.patrol_right = spawn.x + spawn.z
		enemy.active = false
		add_child(enemy)
		enemies.append(enemy)

	player = Player.new()
	player.name = "Exploradora"
	player.position = Stage.SPAWN
	add_child(player)
	player.died.connect(_respawn)
	player.jumped.connect(_on_jump)

	_camera = Camera2D.new()
	_camera.name = "Camara"
	_camera.position = VIEW_CENTER
	add_child(_camera)
	_camera.make_current()

	_sound = Sound.new()
	_sound.name = "Sonido"
	add_child(_sound)
	_ui = Interface.new()
	_ui.name = "Interfaz"
	add_child(_ui)
	_ui.start_requested.connect(_begin)
	_ui.pause_requested.connect(_toggle_pause)
	_ui.restart_requested.connect(_begin)
	_ui.mute_requested.connect(_toggle_sound)
	_ui.show_title()


func _process(delta: float) -> void:
	if mode == Mode.PLAY:
		var follow := clampf(player.position.x + 110.0, VIEW_CENTER.x, Stage.WORLD_WIDTH - VIEW_CENTER.x)
		_camera.position.x = lerpf(_camera.position.x, follow, 1.0 - exp(-5.8 * delta))
		_ui.update_hint(player.position.x, checkpoint_reached)
	_backdrop.camera_x = _camera.position.x
	_lights.camera_x = _camera.position.x


func _physics_process(delta: float) -> void:
	if mode != Mode.PLAY:
		return
	elapsed += delta
	if not player.alive:
		return

	player.position.x = clampf(player.position.x, Player.HITBOX_SIZE.x * 0.5,
		Stage.WORLD_WIDTH - Player.HITBOX_SIZE.x * 0.5)
	var point := player.position
	if point.y > FALL_BOUNDARY:
		player.take_hit(point.x)
		return

	var bounds := Rect2(point - Player.HITBOX_SIZE * 0.5, Player.HITBOX_SIZE)
	for hazard in _hazards:
		if bounds.intersects(hazard):
			player.take_hit(hazard.get_center().x)
			return
	_check_enemies(bounds)
	if not player.alive:
		return

	for index in _lights.locations.size():
		if collected.has(index):
			continue
		var light := _lights.light_position(index)
		if point.distance_squared_to(light) < pow(LIGHT_RADIUS, 2.0):
			collected[index] = true
			_lights.burst(light)
			_ui.update_score(collected.size(), Stage.LIGHTS.size())
			_sound.cue("firefly", collected.size())

	if not _seen_enemy_hint and point.x > 344 and point.x < 550:
		_seen_enemy_hint = true
		_ui.notify("Salta sobre las sombras para disiparlas")
	if not checkpoint_reached and absf(point.x - Stage.CHECKPOINT.x) < 29 and absf(point.y - Stage.CHECKPOINT.y) < 80:
		checkpoint_reached = true
		_lights.checkpoint_lit = true
		_lights.burst(Stage.CHECKPOINT + Vector2(14, -45))
		_ui.notify("Punto de control encendido")
		_sound.cue("checkpoint")
	if absf(point.x - Stage.GOAL.x) < 34 and absf(point.y - Stage.GOAL.y) < 42:
		_finish()


func _check_enemies(player_bounds: Rect2) -> void:
	for enemy in enemies:
		if enemy.defeated:
			continue
		var enemy_bounds := Rect2(enemy.position - Enemy.HITBOX_SIZE * 0.5, Enemy.HITBOX_SIZE)
		var previous_feet := player.previous_position.y + Player.HITBOX_SIZE.y * 0.5
		var hits_top := player.velocity.y > 55.0 and previous_feet <= enemy_bounds.position.y + 8.0
		if hits_top and player_bounds.grow(2.0).intersects(enemy_bounds):
			enemy.defeat()
			player.bounce()
			_lights.burst(enemy.position)
			_sound.cue("stomp")
		elif player_bounds.grow(-2.0).intersects(enemy_bounds):
			player.take_hit(enemy.position.x)
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"pause_game"):
		_toggle_pause()
	elif event.is_action_pressed(&"restart_game") and mode != Mode.TITLE:
		_begin()
	elif event.is_action_pressed(&"ui_accept"):
		if mode == Mode.TITLE or mode == Mode.VICTORY:
			_begin()
		elif mode == Mode.PAUSE:
			_toggle_pause()


func _begin() -> void:
	collected.clear()
	checkpoint_reached = false
	deaths = 0
	elapsed = 0.0
	_seen_enemy_hint = false
	for index in enemies.size():
		var spawn := Stage.ENEMIES[index]
		enemies[index].reset_at(Vector2(spawn.x, spawn.y))
	player.reset_at(Stage.SPAWN)
	_camera.position = VIEW_CENTER
	_lights.checkpoint_lit = false
	_lights.beacon_lit = false
	_lights.clear_bursts()
	_ui.clear_notification()
	_ui.update_score(0, Stage.LIGHTS.size())
	_ui.show_gameplay()
	_set_mode(Mode.PLAY)


func _toggle_pause() -> void:
	if mode == Mode.PLAY:
		_set_mode(Mode.PAUSE)
		_ui.show_pause()
	elif mode == Mode.PAUSE:
		_set_mode(Mode.PLAY)
		_ui.show_gameplay()


func _set_mode(next: Mode) -> void:
	mode = next
	player.active = mode == Mode.PLAY
	for enemy in enemies:
		enemy.active = mode == Mode.PLAY
	_lights.animate = mode != Mode.PAUSE


func _respawn() -> void:
	deaths += 1
	_sound.cue("death")
	var target := Stage.CHECKPOINT if checkpoint_reached else Stage.SPAWN
	player.reset_at(target)
	_camera.position.x = clampf(target.x + 110.0, VIEW_CENTER.x, Stage.WORLD_WIDTH - VIEW_CENTER.x)
	_ui.flash_respawn()


func _finish() -> void:
	_set_mode(Mode.VICTORY)
	_lights.beacon_lit = true
	_camera.position.x = Stage.WORLD_WIDTH - VIEW_CENTER.x
	_sound.cue("victory")
	_ui.show_victory(collected.size(), Stage.LIGHTS.size(), deaths, elapsed)


func _toggle_sound() -> void:
	_muted = not _muted
	_sound.set_muted(_muted)
	_ui.set_muted(_muted)


func _on_jump() -> void:
	_sound.cue("jump")
