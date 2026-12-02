extends Node2D

# Comparte contacto y pisotón entre el planeador y el vigía de rayo.
const Player := preload("res://scripts/player.gd")
const HAZE := Color("bc8ce9")
const TEAL := Color("7ef2df")
const THREAT := Color("ffae71")
const BEAM_START := 18.0
const BEAM_RANGE := 161.0
const SHOT_TIME := 0.99
const LIVE_TIME := 0.24
const ORBIT_MARGIN := 56.0

var kind := "volador"
var radius := 42.0
var active := true
var defeated := false

var _origin: Vector2
var _time := 0.0
var _aim := 1.0
var _shot := 0.0
var _beam_reach := BEAM_RANGE
var _beam_ray: PhysicsRayQueryParameters2D
var _cooldown := 0.45
var _fade := 0.0


func _ready() -> void:
	_origin = position
	_time = fposmod(position.x * 0.016, TAU)
	if kind == "vigia":
		# Se reutiliza la consulta durante el disparo, incluso si cruza una plataforma móvil.
		_beam_ray = PhysicsRayQueryParameters2D.new()
		_beam_ray.collision_mask = 1
		_beam_ray.hit_from_inside = true


func reset_actor() -> void:
	position = _origin
	reset_physics_interpolation()
	_time = fposmod(position.x * 0.016, TAU)
	_aim = 1.0
	_cooldown = 0.45
	_shot = 0.0
	_beam_reach = BEAM_RANGE
	defeated = false
	_fade = 0.0
	show()
	queue_redraw()


func tick(delta: float, player: Player) -> bool:
	if not active:
		return false
	if defeated:
		if visible:
			_fade += delta
			if _fade >= 0.34:
				hide()
			else:
				_redraw_in_view(ORBIT_MARGIN)
		return false
	_time += delta
	if kind == "vigia":
		var was_shooting := _shot > 0.0
		_tick_sentry(delta, player.global_position - global_position, player)
		# El vigía en reposo es estático. El último paso borra el rayo incluso fuera de cámara.
		if was_shooting and _shot == 0.0:
			queue_redraw()
		elif _shot > 0.0:
			_redraw_in_view(BEAM_RANGE + 14.0)
	else:
		position = _origin + Vector2(sin(_time * 2.0) * radius, sin(_time * 3.15) * 15.0)
		_redraw_in_view(ORBIT_MARGIN)
	if not player.alive:
		return false
	var body := Rect2(global_position - Vector2(18, 13), Vector2(36, 27))
	var runner := player.hitbox()
	var on_top := player.velocity.y > 45.0 and player.previous_feet_y() <= body.position.y + 9.0
	if on_top and runner.grow(2).intersects(body):
		defeated = true
		player.bounce()
		_redraw_in_view(BEAM_RANGE + 14.0)
		return true
	if runner.grow(-2).intersects(body):
		player.take_hit(global_position.x)
	return false


func _redraw_in_view(margin: float) -> void:
	if get_viewport_rect().grow(margin).has_point(get_global_transform_with_canvas().origin):
		queue_redraw()


func _tick_sentry(delta: float, hero: Vector2, player: Player) -> void:
	if _shot <= 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _cooldown > 0.0 or absf(hero.x) >= 190.0 or absf(hero.y) >= 53.0:
			return
		_aim = 1.0 if hero.x >= 0.0 else -1.0
		_shot = SHOT_TIME
	else:
		_shot = maxf(0.0, _shot - delta)
	if _shot == 0.0:
		_cooldown = 1.55
		return
	# El aviso y el rayo usan el mismo alcance recortado por el terreno desde el inicio.
	var origin := global_position
	_beam_ray.from = origin + Vector2((BEAM_START - 1.0) * _aim, -1.0)
	_beam_ray.to = origin + Vector2(BEAM_RANGE * _aim, -1.0)
	var wall := get_world_2d().direct_space_state.intersect_ray(_beam_ray)
	_beam_reach = BEAM_RANGE if wall.is_empty() else absf(float(wall.position.x) - origin.x)
	if _shot <= LIVE_TIME:
		var direction_x := hero.x * _aim
		if direction_x > BEAM_START and direction_x < _beam_reach and absf(hero.y + 1.0) < 22.0:
			player.take_hit(origin.x)


func _draw() -> void:
	if defeated:
		var fade := clampf(_fade / 0.34, 0.0, 1.0)
		for i in range(7):
			var ray := Vector2.from_angle(i * TAU / 7.0)
			draw_circle(ray * (9.0 + 30.0 * fade), 2.4, Color(HAZE, 1.0 - fade), true)
		return
	if kind == "vigia":
		_draw_sentry()
	else:
		_draw_flyer()


func _draw_sentry() -> void:
	if _beam_reach > BEAM_START and _shot > LIVE_TIME:
		var shade := Color(THREAT, 0.34 + sin(_time * 21.0) * 0.14)
		draw_line(Vector2(BEAM_START * _aim, -1), Vector2(_beam_reach * _aim, -1), shade, 2.0, true)
		for i in range(4):
			if 40 + i * 30 < _beam_reach:
				draw_circle(Vector2((40 + i * 30) * _aim, -1), 2.0, shade, true)
	elif _beam_reach > BEAM_START and _shot > 0.0:
		var beam_start := Vector2(BEAM_START * _aim, -1)
		var beam_end := Vector2(_beam_reach * _aim, -1)
		draw_line(beam_start, beam_end, Color(THREAT, 0.34), 13, true)
		draw_line(beam_start, beam_end, THREAT, 3, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, 13), Vector2(-16, -5), Vector2(0, -17),
		Vector2(16, -5), Vector2(18, 13)]), Color("423a58"))
	draw_polyline(PackedVector2Array([Vector2(-18, 13), Vector2(-16, -5), Vector2(0, -17),
		Vector2(16, -5), Vector2(18, 13)]), HAZE, 2.0, true)
	draw_circle(Vector2(_aim * 5, -1), 5, THREAT if _shot > 0 else TEAL, true)
	draw_circle(Vector2(_aim * 6.5, -1), 2.25, Color("272438"), true)


func _draw_flyer() -> void:
	var flap := sin(_time * 21.0) * 8.0
	for facing in [-1.0, 1.0]:
		var side := float(facing)
		var wing := PackedVector2Array([Vector2(side * 7, 0), Vector2(side * 20, -12 + flap),
			Vector2(side * 28, -6 + flap), Vector2(side * 20, 9 + flap), Vector2(side * 9, 7)])
		draw_colored_polygon(wing, Color("514971"))
		draw_polyline(wing, HAZE, 1.3, true)
	draw_circle(Vector2.ZERO, 11, Color("282740"), true)
	draw_arc(Vector2.ZERO, 11, 0, TAU, 22, HAZE, 1.4, true)
	draw_circle(Vector2(-3.5, -1), 1.9, TEAL, true)
	draw_circle(Vector2(3.5, -1), 1.9, TEAL, true)
