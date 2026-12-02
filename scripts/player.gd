@tool
extends CharacterBody2D

signal died
signal jumped

const HITBOX_SIZE := Vector2(28.0, 38.0)
const SHORT_JUMP_SPEED := -260.0
const FALL_SPEED := 940.0
const COYOTE_TIME := 0.11
const BUFFER_TIME := 0.13
const HIT_DURATION := 0.19
const RESPAWN_GRACE := 0.55

const INK := Color("172630")
const COAT := Color("e39848")
const COAT_LIGHT := Color("ffd07d")
const COAT_SHADE := Color("ac583c")
const FACE := Color("ffddad")
const GLOVE := Color("6c3f36")

@export_range(50.0, 800.0, 1.0) var run_speed := 300.0
@export_range(100.0, 1200.0, 1.0) var jump_speed := 610.0
@export_range(200.0, 3500.0, 1.0) var gravity := 1500.0

var active := false
var alive := true
var previous_position := Vector2.ZERO

var _facing := 1.0
var _coyote_left := 0.0
var _buffer_left := 0.0
var _can_cut_jump := false
var _invulnerable_left := 0.0
var _hit_left := 0.0
var _hit_direction := 1.0
var _animation_time := 0.0
var _walk_cycle := 0.0
var _dust_left := 0.0
var _dust_position := Vector2.ZERO


func _ready() -> void:
	previous_position = global_position


func hitbox() -> Rect2:
	var body: CollisionShape2D = $Cuerpo
	var rectangle := body.shape as RectangleShape2D
	var size := rectangle.size if rectangle != null else HITBOX_SIZE
	return Rect2(body.global_position - size * 0.5, size)


func previous_feet_y() -> float:
	return previous_position.y + hitbox().end.y - global_position.y


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not active:
		return
	if not alive:
		if _hit_left > 0.0:
			_hit_left = maxf(0.0, _hit_left - delta)
			queue_redraw()
			if _hit_left == 0.0:
				died.emit()
		return

	previous_position = global_position
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	_dust_left = maxf(0.0, _dust_left - delta)
	_animation_time += delta
	var was_on_floor := is_on_floor()
	if was_on_floor:
		_coyote_left = COYOTE_TIME
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
		velocity.y = minf(velocity.y + gravity * delta, FALL_SPEED)

	var direction := Input.get_axis(&"move_left", &"move_right")
	if absf(direction) > 0.05:
		_facing = signf(direction)
		var acceleration := 3100.0 if was_on_floor else 2250.0
		velocity.x = move_toward(velocity.x, direction * run_speed, acceleration * delta)
	else:
		var braking := 3700.0 if was_on_floor else 1400.0
		velocity.x = move_toward(velocity.x, 0.0, braking * delta)

	_buffer_left = maxf(0.0, _buffer_left - delta)
	if Input.is_action_just_pressed(&"jump"):
		_buffer_left = BUFFER_TIME
	if _buffer_left > 0.0 and _coyote_left > 0.0:
		_can_cut_jump = Input.is_action_pressed(&"jump")
		velocity.y = -jump_speed if _can_cut_jump else maxf(-jump_speed, SHORT_JUMP_SPEED)
		_buffer_left = 0.0
		_coyote_left = 0.0
		_kick_dust()
		jumped.emit()
	if _can_cut_jump and not Input.is_action_pressed(&"jump"):
		velocity.y = maxf(velocity.y, SHORT_JUMP_SPEED)
		_can_cut_jump = false

	var impact_speed := velocity.y
	move_and_slide()
	if is_on_floor():
		_walk_cycle += absf(velocity.x) * delta * 0.054
		if not was_on_floor and impact_speed > 230.0:
			_kick_dust()
	queue_redraw()


func take_hit(source_x: float) -> void:
	if not active or not alive or _invulnerable_left > 0.0:
		return
	alive = false
	velocity = Vector2.ZERO
	_hit_left = HIT_DURATION
	_hit_direction = 1.0 if global_position.x >= source_x else -1.0
	queue_redraw()


func reset_at(where: Vector2) -> void:
	global_position = where
	previous_position = where
	velocity = Vector2.ZERO
	_coyote_left = 0.0
	_buffer_left = 0.0
	_can_cut_jump = false
	_hit_left = 0.0
	_dust_left = 0.0
	if not alive:
		_invulnerable_left = RESPAWN_GRACE
	alive = true
	queue_redraw()


func bounce() -> void:
	if alive:
		velocity.y = -455.0
		_coyote_left = 0.0
		_buffer_left = 0.0
		_can_cut_jump = false
		_kick_dust()


func _kick_dust() -> void:
	_dust_left = 0.23
	_dust_position = global_position + Vector2(0.0, 17.0)


func _draw() -> void:
	if _dust_left > 0.0:
		_draw_dust()
	if not alive:
		_draw_hit_particles()
		return
	if _invulnerable_left > 0.0 and int(_invulnerable_left * 20.0) % 2 == 0:
		return

	var walking := is_on_floor() and absf(velocity.x) > 16.0
	var stride := sin(_walk_cycle) * minf(1.0, absf(velocity.x) / run_speed)
	var bob := sin(_animation_time * 4.0) * 0.65
	if walking:
		bob = -absf(stride) * 1.8
	var lean := 0.09 * minf(absf(velocity.x) / run_speed, 1.0)
	draw_set_transform(Vector2(0.0, bob), _facing * lean, Vector2(_facing, 1.0))

	var back_foot := Vector2(-6.0, 17.0)
	var front_foot := Vector2(6.0, 17.0)
	if walking:
		back_foot += Vector2(5.0 * stride, -maxf(0.0, stride) * 5.0)
		front_foot += Vector2(-5.0 * stride, minf(0.0, stride) * 5.0)
	elif not is_on_floor():
		back_foot += Vector2(-3.0, -3.0)
		front_foot += Vector2(3.0, -5.0)
	var lantern := Vector2(19.0, 8.0 + sin(_animation_time * 6.5) * 1.3)
	_draw_lantern_glow(lantern)
	_draw_boot(Vector2(-5.0, 9.0), back_foot, Color("714c44"))
	_draw_boot(Vector2(5.0, 9.0), front_foot, Color("ad7551"))
	_draw_coat()
	_draw_hood()
	_draw_lantern(lantern)
	draw_set_transform(Vector2.ZERO)


func _draw_boot(hip: Vector2, foot: Vector2, leather: Color) -> void:
	draw_line(hip, foot, INK, 7.0, true)
	draw_line(hip, foot - Vector2(0.0, 1.0), leather, 4.0, true)
	draw_line(foot - Vector2(2.0, 0.0), foot + Vector2(4.5, 0.0), INK, 5.0, true)
	draw_line(foot - Vector2(1.0, 0.5), foot + Vector2(4.0, -0.5), leather, 2.0, true)


func _draw_coat() -> void:
	_shape([
		Vector2(-9.0, -4.0), Vector2(5.0, -5.0), Vector2(10.0, 3.0),
		Vector2(10.0, 10.0), Vector2(4.0, 13.0), Vector2(-5.0, 12.0),
		Vector2(-12.0, 9.0), Vector2(-9.0, 3.0),
	], COAT)
	_shape([
		Vector2(-9.0, 0.0), Vector2(-2.0, 0.0), Vector2(-3.0, 6.0),
		Vector2(2.0, 12.0), Vector2(-5.0, 11.0), Vector2(-11.0, 9.0),
	], COAT_SHADE, 0.0)
	draw_line(Vector2(2.0, 0.0), Vector2(4.0, 10.0), COAT_LIGHT, 1.4, true)
	draw_circle(Vector2(5.0, 5.0), 1.05, GLOVE)
	draw_circle(Vector2(5.7, 8.7), 1.05, GLOVE)
	draw_line(Vector2(-5.5, 6.0), Vector2(-2.0, 7.0), COAT_LIGHT, 1.4, true)


func _draw_hood() -> void:
	_shape([
		Vector2(-13.0, -9.0), Vector2(-11.0, -15.0), Vector2(-5.0, -20.0),
		Vector2(2.0, -20.0), Vector2(8.0, -17.0), Vector2(12.0, -12.0),
		Vector2(11.0, -6.0), Vector2(6.0, -2.0), Vector2(-5.0, -1.0),
		Vector2(-11.0, -3.0),
	], COAT)
	draw_polyline(PackedVector2Array([
		Vector2(-11.0, -11.0), Vector2(-7.0, -17.0), Vector2(-2.0, -18.9),
		Vector2(4.0, -18.0),
	]), COAT_LIGHT, 1.6, true)
	_shape([
		Vector2(2.0, -15.0), Vector2(8.0, -15.0), Vector2(11.0, -11.0),
		Vector2(10.0, -6.0), Vector2(5.0, -5.0), Vector2(2.0, -8.0),
	], FACE)
	draw_line(Vector2(7.0, -11.2), Vector2(7.0, -9.3), INK, 1.9, true)
	draw_line(Vector2(-5.0, -2.0), Vector2(5.0, -2.0), COAT_LIGHT, 1.7, true)


func _draw_lantern_glow(lantern: Vector2) -> void:
	var pulse := 0.85 + sin(_animation_time * 5.8) * 0.15
	for ring in range(5, 0, -1):
		var radius := 5.0 + float(ring) * 4.0
		draw_circle(lantern, radius, Color(1.0, 0.62, 0.22, 0.027 * pulse * (6.0 - ring)))


func _draw_lantern(lantern: Vector2) -> void:
	var hand := lantern + Vector2(-1.0, -8.0)
	draw_line(Vector2(4.0, -0.5), hand, INK, 7.5, true)
	draw_line(Vector2(4.0, -0.5), hand - Vector2(1.0, 0.0), COAT, 4.8, true)
	draw_circle(hand, 2.7, GLOVE)
	draw_arc(lantern + Vector2(0.0, -4.8), 3.0, PI, TAU, 10, INK, 1.5, true)
	_shape([
		lantern + Vector2(-4.0, -5.0), lantern + Vector2(3.8, -5.0),
		lantern + Vector2(4.4, 4.0), lantern + Vector2(-4.0, 4.0),
	], Color("ffbb48"))
	draw_line(lantern + Vector2(-1.3, -3.0), lantern + Vector2(-1.3, 2.0), Color("fff8bf"), 1.8, true)
	draw_line(lantern + Vector2(-4.7, -5.0), lantern + Vector2(4.7, -5.0), INK, 1.8, true)
	draw_line(lantern + Vector2(-4.7, 4.0), lantern + Vector2(4.7, 4.0), INK, 1.8, true)


func _draw_dust() -> void:
	var age := 1.0 - _dust_left / 0.23
	var origin := to_local(_dust_position)
	for index in range(4):
		var offset := float(index) - 1.5
		var point := origin + Vector2(offset * (5.0 + age * 8.0), -age * (3.0 + absf(offset) * 4.0))
		draw_circle(point, (1.0 - age) * 2.3, Color(0.71, 0.87, 0.79, 0.38 * (1.0 - age)))


func _draw_hit_particles() -> void:
	var age := 1.0 - _hit_left / HIT_DURATION
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var direction := Vector2.from_angle(angle)
		var point := direction * (4.0 + age * 25.0) + Vector2(_hit_direction * age * 7.0, -age * 6.0)
		var opacity := 1.0 - age
		var glow := Color(1.0, 0.64, 0.3, opacity)
		draw_line(point, point + direction * (1.0 + 4.0 * opacity), glow, 2.1, true)


func _shape(points: Array[Vector2], fill: Color, thickness := 1.5) -> void:
	var polygon := PackedVector2Array(points)
	draw_colored_polygon(polygon, fill)
	if thickness > 0.0:
		polygon.append(polygon[0])
		draw_polyline(polygon, INK, thickness, true)
