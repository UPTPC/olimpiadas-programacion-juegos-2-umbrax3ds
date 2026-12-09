extends Node2D
## Coordina un nivel: monta sus elementos editables y resuelve sus interacciones.

signal completed
signal map_requested
signal mute_changed(muted: bool)

const Nivel := preload("res://scripts/nivel_editable.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Boss := preload("res://scripts/boss.gd")
const Gate := preload("res://scripts/puerta_bruma.gd")
const EnemyScene := preload("res://scenes/personajes/sombra.tscn")
const BossScene := preload("res://scenes/jefe.tscn")
const Acechador := preload("res://scripts/acechador.gd")
const PlataformaMovil := preload("res://scripts/plataforma_movil.gd")
const Backdrop := preload("res://scripts/backdrop.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Lights := preload("res://scripts/lights.gd")
const Interface := preload("res://scripts/interface.gd")
const Sound := preload("res://scripts/sound.gd")
const Musica := preload("res://scripts/musica.gd")

const VIEW_CENTER := Vector2(576, 324)
const FALL_BOUNDARY := 738.0
const LIGHT_RADIUS := 24.0
const BOSS_TRIGGER := 315.0
const GATE_OFFSET := 320.0
const DASH_LANTERN_RADIUS := 35.0

enum Mode { PLAY, PAUSE, VICTORY }

var mode := Mode.PLAY
var layout: Nivel
var enemies: Array[Enemy] = []
var collected: Dictionary[int, bool] = {}
var checkpoint_reached := false
var deaths := 0
var elapsed := 0.0

@onready var player: Player = $Exploradora
@onready var _camera: Camera2D = $Camara
@onready var _backdrop: Backdrop = $Cielo/Fondo
@onready var _terrain: Terrain = $Terreno
@onready var _lights: Lights = $Luces
@onready var _enemy_holder: Node2D = $Enemigos
@onready var _ui: Interface = $Interfaz
@onready var _sound: Sound = $Sonido
@onready var _music: Musica = get_node("/root/Musica")

var _hazards: Array[Rect2] = []
var _enemy_spawns: Array[Vector2] = []
var _acechadores: Array[Acechador] = []
var _moving_platforms: Array[PlataformaMovil] = []
var _dash_lanterns: Array[Vector2] = []
var _fireflies: Array[Vector2] = []
var _resting_lanterns: Dictionary[int, float] = {}
var _signs: Array[Marker2D] = []
var _sign_positions: Array[Vector2] = []
var _seen_signs: Dictionary[int, bool] = {}
var _camera_tremor := 0.0
var _light_total := 0
var _spawn: Vector2
var _checkpoint: Vector2
var _goal: Vector2
var _boss: Boss
var _gate: Gate
var _boss_started := false
var _boss_complete := false
var _muted := false
var _seen_enemy_hint := false


func configure(level: Nivel, muted := false) -> void:
	# El mapa o la vista previa F6 inyectan el nivel antes de añadir Partida al árbol.
	layout = level
	_muted = muted


func _ready() -> void:
	if layout == null:
		var default_level: PackedScene = load("res://scenes/niveles/01-sendero.tscn")
		layout = default_level.instantiate()
		add_child(layout)
		map_requested.connect(_return_to_title)
	_spawn = _marker_point(^"Inicio", Vector2(120, 508))
	_checkpoint = _marker_point(^"PuntoDeControl", _spawn)
	_goal = _marker_point(^"Meta", Vector2(layout.world_width - 120, 508))
	var spikes := layout.hazard_rects()
	_terrain.build(layout.terrain_rects(), spikes)
	_terrain.modulate = layout.stage_tint
	_backdrop.modulate = layout.stage_tint.lerp(Color.WHITE, 0.48)
	# Solo la franja donde están las puntas causa daño. El rectángulo del editor da más contexto.
	for spikes_rect in spikes:
		var height := minf(19.0, spikes_rect.size.y)
		var inset := minf(5.0, spikes_rect.size.x * 0.15)
		_hazards.append(Rect2(spikes_rect.position.x + inset, spikes_rect.end.y - height,
			spikes_rect.size.x - inset * 2.0, height))
	layout.hide_guides()

	_lights.checkpoint = _checkpoint
	_lights.goal = _goal
	_lights.campsite = _spawn + Vector2(69.0, 20.0)
	_lights.found = collected
	_fireflies = layout.fireflies()
	_lights.locations = _fireflies
	_light_total = _fireflies.size()
	_setup_enemies()
	_setup_parkour()
	var boss_marker := layout.marker(^"Jefe")
	if boss_marker != null:
		_make_boss(layout.to_local(boss_marker.global_position))
		_lights.lighthouse_goal = true

	player.died.connect(_respawn)
	player.jumped.connect(_on_jump)
	player.light_changed.connect(_ui.update_light)
	player.dash_changed.connect(_ui.update_dash)
	player.dashed.connect(_on_dash)
	player.damaged.connect(_on_damage)
	player.z_index = 2
	_camera.make_current()
	_ui.pause_requested.connect(_toggle_pause)
	_ui.restart_requested.connect(_begin)
	_ui.mute_requested.connect(_toggle_sound)
	_ui.map_requested.connect(map_requested.emit)
	_ui.set_muted(_muted)
	_sound.set_muted(_muted)
	_begin()


func _setup_enemies() -> void:
	for marker in layout.markers_in(^"Enemigos"):
		var at := layout.to_local(marker.global_position)
		var kind := str(marker.get_meta("tipo", "sombra"))
		var range_x := maxf(0.0, float(marker.get_meta("patrulla", 32.0)))
		if kind == "volador" or kind == "vigia":
			var watcher := Acechador.new()
			watcher.name = marker.name
			watcher.kind = kind
			watcher.radius = range_x
			watcher.position = at
			_enemy_holder.add_child(watcher)
			_acechadores.append(watcher)
			continue
		var enemy: Enemy = EnemyScene.instantiate()
		enemy.name = marker.name
		enemy.position = at
		enemy.patrol_left = to_global(at).x - range_x
		enemy.patrol_right = to_global(at).x + range_x
		_enemy_holder.add_child(enemy)
		enemies.append(enemy)
		_enemy_spawns.append(at)


func _setup_parkour() -> void:
	# Los marcadores permiten cambiar trayectorias y recargas sin tocar este controlador.
	for marker in layout.markers_in(^"PlataformasMoviles"):
		var platform := PlataformaMovil.new()
		platform.name = marker.name
		platform.position = layout.to_local(marker.global_position)
		platform.width = clampf(float(marker.get_meta("ancho", 86.0)), 32.0, 440.0)
		platform.travel = marker.get_meta("desplazamiento", Vector2(0, -100))
		platform.period = maxf(0.65, float(marker.get_meta("tiempo", 3.1)))
		add_child(platform)
		_moving_platforms.append(platform)
	for marker in layout.markers_in(^"Faroles"):
		_dash_lanterns.append(layout.to_local(marker.global_position))
	_lights.dash_lanterns = _dash_lanterns
	_lights.resting_lanterns = _resting_lanterns
	_signs = layout.markers_in(^"Carteles")
	for signpost in _signs:
		_sign_positions.append(layout.to_local(signpost.global_position))
	_lights.guides = _sign_positions


func _process(delta: float) -> void:
	# La cámara se suaviza aquí, aunque los actores interpolen sus pasos de física.
	if mode == Mode.PLAY:
		_camera.position.x = lerpf(_camera.position.x, _follow_x(player.position.x), 1.0 - exp(-5.8 * delta))
		_ui.update_hint(player.position.x, checkpoint_reached, layout.show_tutorial)
	if _camera_tremor > 0.0:
		_camera_tremor = move_toward(_camera_tremor, 0.0, delta * 31.0)
		_camera.offset = Vector2(sin(elapsed * 125.0), cos(elapsed * 99.0)) * _camera_tremor
	_backdrop.camera_x = _camera.position.x
	_lights.camera_x = _camera.position.x


func _physics_process(delta: float) -> void:
	# Esta escena tiene prioridad 10: observa las posiciones después de mover a los actores.
	if mode != Mode.PLAY:
		return
	elapsed += delta
	if not player.alive:
		return
	var bounds := player.hitbox()
	var half_width := bounds.size.x * 0.5
	var clamped_x := clampf(player.position.x, half_width, layout.world_width - half_width)
	if clamped_x != player.position.x:
		player.position.x = clamped_x
		bounds = player.hitbox()
	var point := player.position
	if point.y > FALL_BOUNDARY:
		player.take_hit(player.global_position.x, true)
		return
	var local_bounds := Rect2(to_local(bounds.position), bounds.size)
	for hazard in _hazards:
		if local_bounds.intersects(hazard):
			player.take_hit(to_global(hazard.get_center()).x)
			return
	_check_enemies(bounds)
	for watcher in _acechadores:
		if watcher.tick(delta, player):
			_lights.burst(to_local(watcher.global_position), Color("bc8ce9"))
			_sound.cue("stomp")
	if not player.alive:
		return
	_check_lights(point)
	_check_parkour(point)
	_check_checkpoint(point)
	_check_boss(delta, point)
	if player.alive and (_boss == null or _boss_complete) and absf(point.x - _goal.x) < 34.0 and absf(point.y - _goal.y) < 42.0:
		_finish()


func _check_lights(point: Vector2) -> void:
	for index in _light_total:
		if absf(_fireflies[index].x - point.x) >= LIGHT_RADIUS or collected.has(index):
			continue
		var light: Vector2 = _lights.light_position(index)
		if point.distance_squared_to(light) < LIGHT_RADIUS * LIGHT_RADIUS:
			collected[index] = true
			_lights.burst(light)
			_ui.update_score(collected.size(), _light_total)
			_sound.cue("firefly", collected.size())
			if collected.size() % 5 == 0:
				player.restore_light()


func _check_parkour(point: Vector2) -> void:
	if not _resting_lanterns.is_empty():
		for index in _resting_lanterns.keys():
			if elapsed >= _resting_lanterns[index]:
				_resting_lanterns.erase(index)
	if not player.dash_ready:
		for index in _dash_lanterns.size():
			if not _resting_lanterns.has(index) and point.distance_squared_to(_dash_lanterns[index]) <= DASH_LANTERN_RADIUS * DASH_LANTERN_RADIUS:
				player.recharge_dash()
				_resting_lanterns[index] = elapsed + 1.1
				_lights.burst(_dash_lanterns[index], Color("91f4de"))
				_sound.cue("charge")
				break
	for index in _signs.size():
		if not _seen_signs.has(index) and point.distance_squared_to(_sign_positions[index]) < 57.0 * 57.0:
			_seen_signs[index] = true
			_ui.notify(str(_signs[index].get_meta("texto", "")))


func _check_checkpoint(point: Vector2) -> void:
	if not _seen_enemy_hint and layout.show_tutorial and point.x > 344 and point.x < 550:
		_seen_enemy_hint = true
		_ui.notify("Salta sobre las sombras para disiparlas")
	if not checkpoint_reached and absf(point.x - _checkpoint.x) < 29 and absf(point.y - _checkpoint.y) < 80:
		checkpoint_reached = true
		_lights.checkpoint_lit = true
		player.restore_light(player.max_light)
		player.recharge_dash()
		_lights.burst(_checkpoint + Vector2(14, -45))
		_ui.notify("Punto de control encendido")
		_sound.cue("checkpoint")


func _check_enemies(player_bounds: Rect2) -> void:
	var stomp_area := player_bounds.grow(2.0)
	var contact_area := player_bounds.grow(-2.0)
	for enemy in enemies:
		if enemy.defeated:
			continue
		var enemy_bounds := enemy.hitbox()
		if not stomp_area.intersects(enemy_bounds):
			continue
		# Los pies del paso anterior distinguen una pisada de un golpe por el costado.
		var hits_top := player.velocity.y > 55.0 and player.previous_feet_y() <= enemy_bounds.position.y + 8.0
		if hits_top:
			enemy.defeat()
			player.bounce()
			_lights.burst(to_local(enemy.global_position))
			_sound.cue("stomp")
		elif contact_area.intersects(enemy_bounds):
			player.take_hit(enemy.global_position.x)
			return


func _make_boss(point: Vector2) -> void:
	_gate = Gate.new()
	_gate.name = "PuertaDeBruma"
	_gate.position = point + Vector2(GATE_OFFSET, 19.0)
	add_child(_gate)
	_boss = BossScene.instantiate()
	_boss.position = point
	_boss.changed.connect(_on_boss_health_changed)
	_boss.defeated.connect(_on_boss_defeated)
	add_child(_boss)


func _check_boss(delta: float, point: Vector2) -> void:
	# Tras derrotar al Guardián, el propio combate abre la puerta mediante su señal.
	if _boss == null or _boss_complete:
		return
	if not _boss_started and point.x >= _boss.position.x - BOSS_TRIGGER:
		_boss_started = true
		_music.play_theme("guardian")
		_ui.set_boss_health(_boss.health, _boss.max_health)
		_ui.notify("Esquiva la embestida y salta sobre el guardián cuando brille en azul")
	if _boss_started:
		_boss.tick(delta, player)


func _on_boss_health_changed(health: int, maximum: int) -> void:
	if _boss_started:
		_ui.set_boss_health(health, maximum)
		if health < maximum:
			_sound.cue("stomp")


func _on_boss_defeated() -> void:
	_boss_complete = true
	_gate.set_sealed(false)
	_ui.hide_boss_health()
	_ui.notify("El paso al faro está abierto")
	_sound.cue("checkpoint")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"pause_game"):
		if mode == Mode.VICTORY:
			map_requested.emit()
		else:
			_toggle_pause()
	elif event.is_action_pressed(&"restart_game"):
		_begin()
	elif event.is_action_pressed(&"ui_accept"):
		if mode == Mode.VICTORY:
			map_requested.emit()
		elif mode == Mode.PAUSE:
			_toggle_pause()


func _begin() -> void:
	# Reiniciar borra la partida del nivel. Reaparecer, en cambio, conserva sus hallazgos.
	collected.clear()
	checkpoint_reached = false
	deaths = 0
	elapsed = 0.0
	_seen_enemy_hint = false
	for index in enemies.size():
		enemies[index].reset_at(to_global(_enemy_spawns[index]))
	player.reset_at(to_global(_spawn))
	_camera.position.x = _follow_x(_spawn.x)
	_camera_tremor = 0.0
	_camera.offset = Vector2.ZERO
	_lights.checkpoint_lit = false
	_lights.beacon_lit = false
	_lights.clear_bursts()
	_resting_lanterns.clear()
	_seen_signs.clear()
	for watcher in _acechadores:
		watcher.reset_actor()
	for platform in _moving_platforms:
		platform.reset_path()
	_reset_boss()
	_ui.clear_notification()
	_ui.update_score(0, _light_total)
	_ui.update_light(player.light, player.max_light)
	_ui.update_dash(player.dash_ready)
	_ui.show_gameplay()
	_ui.show_chapter(layout.level_title, layout.chapter_intro)
	_music.play_theme("ruta")
	_set_mode(Mode.PLAY)


func _reset_boss() -> void:
	if _boss == null:
		return
	_boss_started = false
	_boss_complete = false
	_boss.reset_fight()
	_gate.set_sealed(true)
	_ui.hide_boss_health()


func _toggle_pause() -> void:
	if mode == Mode.PLAY:
		_set_mode(Mode.PAUSE)
		_ui.show_pause(layout.level_title)
	elif mode == Mode.PAUSE:
		_set_mode(Mode.PLAY)
		_ui.show_gameplay()


func _set_mode(next: Mode) -> void:
	mode = next
	player.active = mode == Mode.PLAY
	for enemy in enemies:
		enemy.active = mode == Mode.PLAY
	for watcher in _acechadores:
		watcher.active = mode == Mode.PLAY
	for platform in _moving_platforms:
		platform.active = mode == Mode.PLAY
	_lights.animate = mode != Mode.PAUSE


func _respawn() -> void:
	# La luz se repone al volver, pero se conservan las luciérnagas y el punto de control.
	deaths += 1
	_sound.cue("death")
	var target := _checkpoint if checkpoint_reached else _spawn
	player.reset_at(to_global(target))
	_camera.position.x = _follow_x(target.x)
	if _boss_started and not _boss_complete:
		_reset_boss()
		_music.play_theme("ruta")
	_ui.flash_respawn()


func _finish() -> void:
	_set_mode(Mode.VICTORY)
	_lights.beacon_lit = _boss != null
	_sound.cue("victory")
	_ui.show_victory(layout.level_title, _boss != null, collected.size(), _light_total, deaths, elapsed)
	completed.emit()


func _toggle_sound() -> void:
	_muted = not _muted
	_sound.set_muted(_muted)
	_music.set_muted(_muted)
	_ui.set_muted(_muted)
	mute_changed.emit(_muted)


func _on_jump() -> void:
	_sound.cue("jump")


func _on_dash() -> void:
	_lights.burst(player.position, Color("91f4de"))
	_sound.cue("dash")


func _on_damage() -> void:
	_camera_tremor = 3.7
	_ui.flash_hit()
	_sound.cue("hit")


func focus_result() -> void:
	_ui.focus_result()


func _marker_point(path: NodePath, fallback: Vector2) -> Vector2:
	var point := layout.marker(path)
	return layout.to_local(point.global_position) if point != null else fallback


func _follow_x(point: float) -> float:
	return clampf(point + 110.0, VIEW_CENTER.x, maxf(VIEW_CENTER.x, layout.world_width - VIEW_CENTER.x))


func _return_to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/faro.tscn")
