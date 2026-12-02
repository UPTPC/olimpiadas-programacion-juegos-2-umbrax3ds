@tool
extends CharacterBody2D

signal died
signal jumped
signal dashed
signal damaged
signal light_changed(current: int, maximum: int)
signal dash_changed(ready: bool)

const HITBOX_SIZE := Vector2(28.0, 38.0)
const SHORT_JUMP_SPEED := -260.0
const FALL_SPEED := 940.0
const COYOTE_TIME := 0.11
const BUFFER_TIME := 0.13
const HIT_DURATION := 0.19
const RESPAWN_GRACE := 0.55
const DAMAGE_GRACE := 1.05
const DASH_SPEED := 850.0
const DASH_DURATION := 0.18
const DASH_BUFFER := 0.10
const ECHO_LIFE := 0.25
const WALL_SLIDE_SPEED := 105.0
const WALL_JUMP_SPEED := 375.0
const WALL_COYOTE := 0.10
const WALL_STEER_TIME := 0.14

const INK := Color("172630")
const COAT := Color("e39848")
const COAT_LIGHT := Color("ffd07d")
const COAT_SHADE := Color("ac583c")
const FACE := Color("ffddad")
const GLOVE := Color("6c3f36")
const DASH_GLOW := Color("81eadd")
const DAMAGE_GLOW := Color("ff916c")

@export_range(50.0, 800.0, 1.0) var run_speed := 300.0
@export_range(100.0, 1200.0, 1.0) var jump_speed := 610.0
@export_range(200.0, 3500.0, 1.0) var gravity := 1500.0
@export_range(1, 9, 1) var max_light := 3

var active := false
var alive := true
var light := 3
var dash_ready := true
var previous_position := Vector2.ZERO

var _facing := 1.0
var _coyote_left := 0.0
var _buffer_left := 0.0
var _can_cut_jump := false
var _invulnerable_left := 0.0
var _hit_left := 0.0
var _hit_direction := 1.0
var _hurt_left := 0.0
var _knockback_left := 0.0
var _dash_left := 0.0
var _dash_buffer_left := 0.0
var _dash_vector := Vector2.RIGHT
var _dash_echoes: Array[Vector3] = []
var _recharge_left := 0.0
var _wall_coyote_left := 0.0
var _wall_normal := 0.0
var _wall_steer_left := 0.0
var _wall_sliding := false
var _animation_time := 0.0
var _walk_cycle := 0.0
var _dust_left := 0.0
var _dust_position := Vector2.ZERO


func _ready() -> void:
	previous_position = global_position
	light = max_light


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
	_tick_feedback(delta)
	_buffer_left = maxf(0.0, _buffer_left - delta)
	_dash_buffer_left = maxf(0.0, _dash_buffer_left - delta)
	if Input.is_action_just_pressed(&"jump"):
		_buffer_left = BUFFER_TIME
	if Input.is_action_just_pressed(&"dash"):
		_dash_buffer_left = DASH_BUFFER
	if not is_dashing() and dash_ready and _dash_buffer_left > 0.0 and _knockback_left == 0.0:
		_start_dash()
	if is_dashing():
		_advance_dash(delta)
	else:
		_advance_normal(delta)
	queue_redraw()


func _tick_feedback(delta: float) -> void:
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	_knockback_left = maxf(0.0, _knockback_left - delta)
	_hurt_left = maxf(0.0, _hurt_left - delta)
	_wall_steer_left = maxf(0.0, _wall_steer_left - delta)
	_dust_left = maxf(0.0, _dust_left - delta)
	_recharge_left = maxf(0.0, _recharge_left - delta)
	_animation_time += delta
	while not _dash_echoes.is_empty() and _animation_time - _dash_echoes[0].z >= ECHO_LIFE:
		_dash_echoes.pop_front()


func _advance_normal(delta: float) -> void:
	var was_on_floor := is_on_floor()
	var direction := Input.get_axis(&"move_left", &"move_right")
	_wall_coyote_left = maxf(0.0, _wall_coyote_left - delta)
	if was_on_floor:
		_coyote_left = COYOTE_TIME
		_wall_coyote_left = 0.0
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
		velocity.y = minf(velocity.y + gravity * delta, FALL_SPEED)
		if is_on_wall():
			_wall_normal = signf(get_wall_normal().x)
			_wall_coyote_left = WALL_COYOTE
	_wall_sliding = not was_on_floor and is_on_wall() and direction * _wall_normal < -0.05 and velocity.y > 0.0
	if _wall_sliding:
		velocity.y = minf(velocity.y, WALL_SLIDE_SPEED)

	if _knockback_left == 0.0 and _wall_steer_left == 0.0:
		if absf(direction) > 0.05:
			_facing = signf(direction)
			var acceleration := 3100.0 if was_on_floor else 2250.0
			velocity.x = move_toward(velocity.x, direction * run_speed, acceleration * delta)
		else:
			var braking := 3700.0 if was_on_floor else 1400.0
			velocity.x = move_toward(velocity.x, 0.0, braking * delta)

	if _buffer_left > 0.0 and _knockback_left == 0.0:
		if _wall_coyote_left > 0.0 and _wall_normal != 0.0 and _wall_steer_left == 0.0:
			_wall_jump()
		elif _coyote_left > 0.0:
			_start_jump(jump_speed)
	if _can_cut_jump and not Input.is_action_pressed(&"jump"):
		velocity.y = maxf(velocity.y, SHORT_JUMP_SPEED)
		_can_cut_jump = false

	var impact_speed := velocity.y
	move_and_slide()
	if is_on_floor():
		recharge_dash()
		_walk_cycle += absf(velocity.x) * delta * 0.054
		if not was_on_floor and impact_speed > 230.0:
			_kick_dust()


func _start_jump(speed: float) -> void:
	_can_cut_jump = Input.is_action_pressed(&"jump")
	velocity.y = -speed if _can_cut_jump else maxf(-speed, SHORT_JUMP_SPEED)
	_buffer_left = 0.0
	_coyote_left = 0.0
	_kick_dust()
	jumped.emit()


func _wall_jump() -> void:
	_facing = _wall_normal
	velocity.x = _wall_normal * WALL_JUMP_SPEED
	_wall_steer_left = WALL_STEER_TIME
	_wall_coyote_left = 0.0
	_wall_sliding = false
	_start_jump(jump_speed * 0.943)


func _start_dash() -> void:
	var aim := Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"aim_up", &"aim_down"))
	var horizontal := signf(aim.x) if absf(aim.x) > 0.1 else 0.0
	var vertical := signf(aim.y) if absf(aim.y) > 0.1 else 0.0
	_dash_vector = Vector2(horizontal, vertical).normalized()
	if _dash_vector.is_zero_approx():
		_dash_vector = Vector2(_facing, 0.0)
	if horizontal != 0.0:
		_facing = horizontal
	_dash_left = DASH_DURATION
	_dash_buffer_left = 0.0
	_coyote_left = 0.0
	_wall_coyote_left = 0.0
	_wall_steer_left = 0.0
	_wall_sliding = false
	_can_cut_jump = false
	_set_dash_ready(false)
	dashed.emit()


func _advance_dash(delta: float) -> void:
	var echo := Vector3(global_position.x, global_position.y, _animation_time)
	if _dash_echoes.is_empty() or _animation_time - _dash_echoes[-1].z > 0.025:
		_dash_echoes.append(echo)
	var fraction := minf(1.0, _dash_left / delta)
	velocity = _dash_vector * DASH_SPEED * fraction
	move_and_slide()
	if is_zero_approx(_dash_vector.y):
		apply_floor_snap()
	_dash_left = maxf(0.0, _dash_left - delta)
	var blocked := (is_on_wall() and absf(_dash_vector.x) > 0.95) \
		or (is_on_ceiling() and _dash_vector.y < 0.0) or (is_on_floor() and _dash_vector.y > 0.0)
	if blocked or _dash_left < 0.0001:
		_dash_left = 0.0
		velocity.x = 0.0 if is_on_wall() else _dash_vector.x * run_speed
		velocity.y = 0.0 if is_on_ceiling() or is_on_floor() else _dash_vector.y * (145.0 if _dash_vector.y < 0.0 else 280.0)
		if is_on_floor():
			recharge_dash()


func is_dashing() -> bool:
	return _dash_left > 0.0


func recharge_dash() -> void:
	if alive and not dash_ready:
		_set_dash_ready(true)
		_recharge_left = 0.26
		queue_redraw()


func _set_dash_ready(ready: bool) -> void:
	if dash_ready != ready:
		dash_ready = ready
		dash_changed.emit(dash_ready)


func restore_light(amount: int = 1) -> void:
	if alive and amount > 0:
		_set_light(mini(light + amount, max_light))


func _set_light(value: int) -> void:
	if light != value:
		light = value
		light_changed.emit(light, max_light)
		queue_redraw()


func take_hit(source_x: float, fatal: bool = false) -> void:
	if not active or not alive or (_invulnerable_left > 0.0 and not fatal):
		return
	_hit_direction = 1.0 if global_position.x >= source_x else -1.0
	_dash_left = 0.0
	_dash_buffer_left = 0.0
	_buffer_left = 0.0
	_can_cut_jump = false
	_wall_sliding = false
	if fatal or light <= 1:
		alive = false
		velocity = Vector2.ZERO
		_hit_left = HIT_DURATION
		_set_light(0)
	else:
		_invulnerable_left = DAMAGE_GRACE
		_hurt_left = 0.26
		_knockback_left = 0.115
		velocity = Vector2(_hit_direction * 265.0, -250.0)
		_set_light(light - 1)
		damaged.emit()
	queue_redraw()


func reset_at(where: Vector2) -> void:
	global_position = where
	previous_position = where
	velocity = Vector2.ZERO
	_coyote_left = 0.0
	_buffer_left = 0.0
	_can_cut_jump = false
	_dash_left = 0.0
	_dash_buffer_left = 0.0
	_dash_echoes.clear()
	_recharge_left = 0.0
	_wall_coyote_left = 0.0
	_wall_steer_left = 0.0
	_wall_sliding = false
	_hit_left = 0.0
	_hurt_left = 0.0
	_knockback_left = 0.0
	_dust_left = 0.0
	_invulnerable_left = RESPAWN_GRACE if not alive else 0.0
	alive = true
	light = max_light
	dash_ready = true
	light_changed.emit(light, max_light)
	dash_changed.emit(dash_ready)
	queue_redraw()


func bounce() -> void:
	if alive:
		velocity.y = -455.0
		_dash_left = 0.0
		_dash_buffer_left = 0.0
		_coyote_left = 0.0
		_buffer_left = 0.0
		_can_cut_jump = false
		_kick_dust()


func _kick_dust() -> void:
	_dust_left = 0.23
	_dust_position = global_position + Vector2(0.0, 17.0)


func _draw() -> void:
	_draw_dash_echoes()
	if _dust_left > 0.0:
		_draw_dust()
	if not alive:
		_draw_hit_particles(_hit_left / HIT_DURATION)
		return
	if _hurt_left > 0.0:
		_draw_hit_particles(_hurt_left / 0.26, 0.62)
	if _recharge_left > 0.0:
		var recharge := _recharge_left / 0.26
		draw_arc(Vector2.ZERO, 21.0 + (1.0 - recharge) * 18.0, -2.85, 2.1,
			22, Color(DASH_GLOW, recharge * 0.49), 1.3, true)
	if _invulnerable_left > 0.0 and int(_invulnerable_left * 20.0) % 2 == 0:
		_draw_echo(Vector2.ZERO, Color(DAMAGE_GLOW, 0.35))
		return

	var walking := is_on_floor() and absf(velocity.x) > 16.0
	var stride := sin(_walk_cycle) * minf(1.0, absf(velocity.x) / run_speed)
	var bob := sin(_animation_time * 4.0) * 0.65
	if walking:
		bob = -absf(stride) * 1.8
	var lean := 0.09 * minf(absf(velocity.x) / run_speed, 1.0)
	if is_dashing():
		lean = 0.24 if absf(_dash_vector.x) > 0.1 else 0.05
		bob = -1.0
	elif _wall_sliding:
		lean = 0.14
		_draw_wall_flecks()
	draw_set_transform(Vector2(0.0, bob), _facing * lean, Vector2(_facing, 1.0))

	var back_foot := Vector2(-6.0, 17.0)
	var front_foot := Vector2(6.0, 17.0)
	if is_dashing():
		back_foot += Vector2(-7.0, -0.5)
		front_foot += Vector2(-3.0, -5.0)
	elif _wall_sliding:
		back_foot += Vector2(-2.0, -2.0)
		front_foot += Vector2(6.0, -4.0)
	elif walking:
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
	var glow := Color("ff9e38") if light > 1 else DAMAGE_GLOW
	if is_dashing():
		glow = DASH_GLOW
	var power := (0.53 + 0.47 * float(light) / float(max_light)) * pulse
	for ring in range(5, 0, -1):
		var radius := 5.0 + float(ring) * 4.0
		draw_circle(lantern, radius, Color(glow, 0.027 * power * (6.0 - ring)))


func _draw_lantern(lantern: Vector2) -> void:
	var hand := lantern + Vector2(-1.0, -8.0)
	draw_line(Vector2(4.0, -0.5), hand, INK, 7.5, true)
	draw_line(Vector2(4.0, -0.5), hand - Vector2(1.0, 0.0), COAT, 4.8, true)
	draw_circle(hand, 2.7, GLOVE)
	draw_arc(lantern + Vector2(0.0, -4.8), 3.0, PI, TAU, 10, INK, 1.5, true)
	var glass := Color("ffbb48") if dash_ready else Color("c27744")
	if is_dashing():
		glass = DASH_GLOW
	_shape([
		lantern + Vector2(-4.0, -5.0), lantern + Vector2(3.8, -5.0),
		lantern + Vector2(4.4, 4.0), lantern + Vector2(-4.0, 4.0),
	], glass)
	var filament := Color("fff8bf") if light > 1 else DAMAGE_GLOW
	draw_line(lantern + Vector2(-1.3, -3.0), lantern + Vector2(-1.3, 2.0), filament, 1.8, true)
	draw_line(lantern + Vector2(-4.7, -5.0), lantern + Vector2(4.7, -5.0), INK, 1.8, true)
	draw_line(lantern + Vector2(-4.7, 4.0), lantern + Vector2(4.7, 4.0), INK, 1.8, true)


func _draw_dust() -> void:
	var age := 1.0 - _dust_left / 0.23
	var origin := to_local(_dust_position)
	for index in range(4):
		var offset := float(index) - 1.5
		var point := origin + Vector2(offset * (5.0 + age * 8.0), -age * (3.0 + absf(offset) * 4.0))
		draw_circle(point, (1.0 - age) * 2.3, Color(0.71, 0.87, 0.79, 0.38 * (1.0 - age)))


func _draw_dash_echoes() -> void:
	for echo in _dash_echoes:
		var visibility := 1.0 - (_animation_time - echo.z) / ECHO_LIFE
		var point := to_local(Vector2(echo.x, echo.y))
		_draw_echo(point, Color(DASH_GLOW, visibility * 0.44))
		var end := point - _dash_vector * (6.0 + visibility * 9.0)
		draw_line(point + Vector2(0.0, -5.0), end + Vector2(0.0, -5.0), Color(DASH_GLOW, visibility * 0.54), 1.5, true)


func _draw_echo(point: Vector2, tint: Color) -> void:
	_shape([
		point + Vector2(-10.0, -14.0), point + Vector2(-4.0, -20.0),
		point + Vector2(5.0, -19.0), point + Vector2(11.0, -10.0),
		point + Vector2(8.0, -2.0), point + Vector2(11.0, 11.0),
		point + Vector2(4.0, 17.0), point + Vector2(-7.0, 16.0),
		point + Vector2(-12.0, 9.0), point + Vector2(-9.0, -1.0),
	], tint, 0.0)


func _draw_wall_flecks() -> void:
	for fleck in range(3):
		var lift := fposmod(_animation_time * 2.8 + float(fleck) * 0.29, 1.0)
		var point := Vector2(-_wall_normal * (13.0 + lift * 4.0), 16.0 - lift * 25.0)
		draw_circle(point, 1.0 + float(fleck % 2) * 0.6, Color(DASH_GLOW, (1.0 - lift) * 0.66))


func _draw_hit_particles(visibility: float, intensity := 1.0) -> void:
	var age := 1.0 - visibility
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var direction := Vector2.from_angle(angle)
		var point := direction * (4.0 + age * 25.0) + Vector2(_hit_direction * age * 7.0, -age * 6.0)
		var glow := Color(DAMAGE_GLOW, visibility * intensity)
		draw_line(point, point + direction * (1.0 + 4.0 * visibility), glow, 2.1, true)


func _shape(points: Array[Vector2], fill: Color, thickness := 1.5) -> void:
	var polygon := PackedVector2Array(points)
	draw_colored_polygon(polygon, fill)
	if thickness > 0.0:
		polygon.append(polygon[0])
		draw_polyline(polygon, INK, thickness, true)
