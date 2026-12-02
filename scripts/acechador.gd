extends Node2D

const Player := preload("res://scripts/player.gd")
const HAZE := Color("bc8ce9")
const TEAL := Color("7ef2df")
const THREAT := Color("ffae71")

var kind := "volador"
var radius := 42.0
var active := true
var defeated := false

var _origin: Vector2
var _time := 0.0
var _aim := 1.0
var _shot := 0.0
var _beam_reach := 161.0
var _cooldown := 0.45
var _fade := 0.0


func _ready() -> void:
	_origin = position
	_time = fposmod(position.x * 0.016, TAU)


func reset_actor() -> void:
	position = _origin
	_time = fposmod(position.x * 0.016, TAU)
	_cooldown = 0.45
	_shot = 0.0
	defeated = false
	_fade = 0.0
	show()
	queue_redraw()


func tick(delta: float, player: Player) -> bool:
	if not active:
		return false
	_time += delta
	queue_redraw()
	if defeated:
		_fade += delta
		if _fade >= 0.34:
			hide()
		return false
	var hero := player.global_position - global_position
	if kind == "vigia":
		_tick_sentry(delta, hero, player)
	else:
		position = _origin + Vector2(sin(_time * 2.0) * radius, sin(_time * 3.15) * 15.0)
	if not player.alive:
		return false
	var body := Rect2(global_position - Vector2(18, 13), Vector2(36, 27))
	var runner := player.hitbox()
	var on_top := player.velocity.y > 45.0 and player.previous_feet_y() <= body.position.y + 9.0
	if on_top and runner.grow(2).intersects(body):
		defeated = true
		player.bounce()
		return true
	if runner.grow(-2).intersects(body):
		player.take_hit(global_position.x)
	return false


func _tick_sentry(delta: float, hero: Vector2, player: Player) -> void:
	if _shot <= 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _cooldown == 0.0 and absf(hero.x) < 190.0 and absf(hero.y) < 53.0:
			_aim = 1.0 if hero.x >= 0.0 else -1.0
			_shot = 0.99
		return
	_shot = maxf(0.0, _shot - delta)
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(17.0 * _aim, -1),
		global_position + Vector2(161.0 * _aim, -1), 1)
	var wall := get_world_2d().direct_space_state.intersect_ray(ray)
	_beam_reach = 161.0 if wall.is_empty() else absf(float(wall.position.x) - global_position.x)
	if _shot <= 0.24 and _shot > 0.0:
		var direction_x := hero.x * _aim
		if direction_x > 18.0 and direction_x < _beam_reach and absf(hero.y + 1.0) < 22.0:
			player.take_hit(global_position.x)
	if _shot == 0.0:
		_cooldown = 1.55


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
	if _shot > 0.24:
		var shade := Color(THREAT, 0.34 + sin(_time * 21.0) * 0.14)
		draw_line(Vector2(18 * _aim, -1), Vector2(_beam_reach * _aim, -1), shade, 2.0, true)
		for i in range(4):
			if 40 + i * 30 < _beam_reach:
				draw_circle(Vector2((40 + i * 30) * _aim, -1), 2.0, shade, true)
	elif _shot > 0:
		draw_line(Vector2(17 * _aim, -1), Vector2(_beam_reach * _aim, -1), Color(THREAT, 0.34), 13, true)
		draw_line(Vector2(17 * _aim, -1), Vector2(_beam_reach * _aim, -1), THREAT, 3, true)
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
