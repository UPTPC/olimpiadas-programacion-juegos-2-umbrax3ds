@tool
extends Node2D

# Guardián del faro. La partida llama a tick después de mover a Nora.
# El nodo permanece en el centro de la arena. Solo cambia el desplazamiento local del cuerpo.
signal changed(health: int, max_health: int)
signal defeated

const Runner := preload("res://scripts/player.gd")

enum Phase { DORMANT, ARRIVAL, WATCH, WARNING, CHARGE, STAGGER, RECOIL, COLLAPSE, FADED }

const MAX_HEALTH := 3
const DASH_LIMIT := 248.0
const BODY_HALF_WIDTH := 48.0
const CROWN_HEIGHT := 67.0
const FLOOR_Y := 19.0
const STAGGER_TIME := 1.75
const COLLAPSE_TIME := 1.05
const DRAW_MARGIN := DASH_LIMIT + 180.0

const INK := Color("171a2b")
const SHADE := Color("2e2949")
const BODY := Color("504367")
const STONE := Color("665a81")
const METAL := Color("a297b2")
const HAZE := Color("a295e7")
const THREAT := Color("ff9968")
const VULNERABLE := Color("84f3f2")
const FLASH := Color("fff3b9")

var health := MAX_HEALTH
var max_health := MAX_HEALTH
var active := false
var is_defeated := false

var _phase := Phase.DORMANT
var _time := 0.0
var _remaining := 0.0
var _duration := 0.0
var _body_x := 0.0
var _target_x := 0.0
var _direction := -1.0


func _process(delta: float) -> void:
	if not active and not is_defeated:
		_time += delta
		_redraw_in_view()


func reset_fight() -> void:
	health = max_health
	active = false
	is_defeated = false
	_body_x = 0.0
	_target_x = 0.0
	_direction = -1.0
	_time = 0.0
	_enter(Phase.DORMANT, 0.0)
	changed.emit(health, max_health)
	queue_redraw()


func tick(delta: float, player: CharacterBody2D) -> void:
	if is_defeated or Engine.is_editor_hint():
		return
	var runner := player as Runner
	if runner == null:
		return
	if not active:
		active = true
		_enter(Phase.ARRIVAL, 1.05)
	_time += delta
	_remaining = maxf(0.0, _remaining - delta)

	# Solo la embestida hace daño y solo el aturdimiento admite un pisotón.
	match _phase:
		Phase.ARRIVAL, Phase.WATCH, Phase.RECOIL:
			if _remaining == 0.0:
				_warn(runner)
		Phase.WARNING:
			if _remaining == 0.0:
				_enter(Phase.CHARGE, 0.0)
		Phase.CHARGE:
			_dash(delta, runner)
		Phase.STAGGER:
			if _remaining > 0.0 and runner.alive:
				_check_stomp(runner)
			elif _remaining == 0.0:
				_enter(Phase.WATCH, 0.36)
		Phase.COLLAPSE:
			if _remaining == 0.0:
				_enter(Phase.FADED, 0.0)
				is_defeated = true
				active = false
				# Borra el dibujo aunque el último fotograma quede fuera de la cámara.
				queue_redraw()
				defeated.emit()
				return
	_redraw_in_view()


func _redraw_in_view() -> void:
	# El margen cubre la trayectoria y los efectos a ambos lados del centro de la arena.
	if Engine.is_editor_hint() or get_viewport_rect().grow(DRAW_MARGIN).has_point(get_global_transform_with_canvas().origin):
		queue_redraw()


func _enter(next: Phase, seconds: float) -> void:
	_phase = next
	_remaining = seconds
	_duration = seconds


func _warn(runner: Runner) -> void:
	# Fija el rumbo al dibujar las flechas y lo mantiene hasta que termine la embestida.
	var runner_x := runner.global_position.x - global_position.x
	var heading := 1.0 if runner_x >= _body_x else -1.0
	_target_x = clampf(runner_x + heading * 106.0, -DASH_LIMIT, DASH_LIMIT)
	if absf(_target_x - _body_x) < 100.0:
		_target_x = -heading * DASH_LIMIT
	_direction = signf(_target_x - _body_x)
	var attacks_survived := float(max_health - health)
	_enter(Phase.WARNING, 0.80 - attacks_survived * 0.065)


func _dash(delta: float, runner: Runner) -> void:
	var start := _body_x
	var speed := 425.0 + float(max_health - health) * 45.0
	_body_x = move_toward(_body_x, _target_x, speed * delta)
	if runner.alive:
		# La caja barrida cubre el espacio entre dos posiciones del guardián.
		var hull := Rect2(Vector2(minf(start, _body_x) - BODY_HALF_WIDTH, -62.0),
			Vector2(absf(_body_x - start) + 2.0 * BODY_HALF_WIDTH, FLOOR_Y + 62.0))
		var runner_box := runner.hitbox()
		runner_box.position -= global_position
		if hull.intersects(runner_box):
			runner.take_hit(global_position.x + _body_x)
	if is_equal_approx(_body_x, _target_x):
		_enter(Phase.STAGGER, STAGGER_TIME)


func _check_stomp(runner: Runner) -> void:
	if runner.velocity.y <= 50.0:
		return
	var crown := global_position + Vector2(_body_x, -CROWN_HEIGHT)
	var feet := runner.hitbox().end.y
	var previous_feet := runner.previous_feet_y()
	if previous_feet > crown.y + 3.0 or feet < crown.y or feet <= previous_feet:
		return
	# Un impulso diagonal puede cruzar el borde de la corona dentro del mismo paso.
	# Se comprueba el punto del cruce vertical, que es donde ocurrió el contacto.
	var crossing := clampf((crown.y - previous_feet) / (feet - previous_feet), 0.0, 1.0)
	var contact_x := lerpf(runner.previous_position.x, runner.global_position.x, crossing)
	if absf(contact_x - crown.x) > 49.0:
		return
	runner.bounce()
	health -= 1
	if health == 0:
		_enter(Phase.COLLAPSE, COLLAPSE_TIME)
	else:
		_enter(Phase.RECOIL, 0.66)
	changed.emit(health, max_health)


func _progress() -> float:
	return 1.0 - _remaining / _duration if _duration > 0.0 else 0.0


func _draw() -> void:
	# El color y el movimiento de la silueta nacen de la misma fase que las colisiones.
	if _phase == Phase.FADED:
		return
	if _phase == Phase.WARNING:
		_draw_warning()
	elif _phase == Phase.CHARGE:
		_draw_wake()
	elif _phase in [Phase.RECOIL, Phase.COLLAPSE]:
		_draw_fragments()
	elif _phase == Phase.ARRIVAL:
		_draw_arrival()

	var tint := HAZE
	if _phase in [Phase.WARNING, Phase.CHARGE]:
		tint = THREAT
	elif _phase == Phase.STAGGER:
		tint = VULNERABLE
	elif _phase in [Phase.RECOIL, Phase.COLLAPSE]:
		tint = FLASH.lerp(VULNERABLE, _progress())

	var fade := 1.0
	var bob := sin(_time * 3.8) * 3.3
	var lean := 0.0
	match _phase:
		Phase.WARNING:
			lean = -_direction * _progress() * 0.12
		Phase.CHARGE:
			lean = _direction * 0.24
			bob += 4.0
		Phase.STAGGER:
			bob *= 0.2
			bob += 7.0
		Phase.RECOIL:
			lean = sin(_progress() * PI) * -_direction * 0.13
			bob -= sin(_progress() * PI) * 12.0
		Phase.COLLAPSE:
			fade = 1.0 - smoothstep(0.24, 0.96, _progress())
			bob -= _progress() * 76.0

	draw_set_transform(Vector2(_body_x, FLOOR_Y - 2.0), 0.0, Vector2(1.0, 0.12))
	draw_circle(Vector2.ZERO, 59.0, Color(INK, 0.60 * fade))
	draw_set_transform(Vector2(_body_x, bob), lean)
	_draw_aura(tint, fade)
	_draw_antler(-1.0, tint, fade)
	_draw_antler(1.0, tint, fade)
	_draw_mantle(tint, fade)
	_draw_mask(tint, fade)
	draw_set_transform(Vector2.ZERO)
	if _phase == Phase.STAGGER:
		_draw_opening()


func _draw_warning() -> void:
	var pulse := 0.50 + 0.50 * sin(_time * 21.0)
	var left := minf(_body_x, _target_x) - 51.0
	var right := maxf(_body_x, _target_x) + 51.0
	var band := PackedVector2Array([
		Vector2(left, FLOOR_Y - 35.0), Vector2(right, FLOOR_Y - 35.0),
		Vector2(right, FLOOR_Y - 2.0), Vector2(left, FLOOR_Y - 2.0),
	])
	draw_polygon(band, PackedColorArray([Color(THREAT, 0.0), Color(THREAT, 0.0),
		Color(THREAT, 0.22 + pulse * 0.17), Color(THREAT, 0.22 + pulse * 0.17)]))
	draw_line(Vector2(left, FLOOR_Y - 3.0), Vector2(right, FLOOR_Y - 3.0),
		Color(THREAT, 0.56 + pulse * 0.40), 2.2, true)
	var start_x := roundi(left) + 18
	for x in range(start_x, roundi(right) - 8, 32):
		var p := Vector2(x, FLOOR_Y - 13.0)
		var brightness := 0.44 + 0.36 * sin(float(x) * 0.075 - _time * 19.0 * _direction)
		draw_polyline(PackedVector2Array([p + Vector2(-5.0 * _direction, -5.0),
			p + Vector2(3.0 * _direction, 0.0), p + Vector2(-5.0 * _direction, 5.0)]),
			Color(THREAT, brightness), 2.0, true)
	var crest := Vector2(_body_x, -119.0)
	draw_line(crest, crest + Vector2(0.0, 13.0), Color(THREAT, 0.56 + pulse * 0.4), 3.0, true)
	draw_circle(crest + Vector2(0.0, 18.0), 1.7, THREAT)


func _draw_wake() -> void:
	for strand in range(9):
		var y := -58.0 + float(strand) * 8.8
		var stream := 44.0 + fposmod(_time * (79.0 + float(strand) * 6.0), 67.0)
		var front := Vector2(_body_x - _direction * (21.0 + float(strand % 3) * 11.0), y)
		var end := front - Vector2(_direction * stream, float(strand % 4) * 2.0)
		draw_line(front, end, Color(THREAT, 0.13 + float(strand % 3) * 0.08), 2.6, true)
	var core := Vector2(_body_x + _direction * 37.0, -25.0)
	draw_arc(core, 37.0, -1.06 if _direction > 0 else 2.08,
		1.06 if _direction > 0 else 4.20, 15, Color(THREAT, 0.68), 2.1, true)


func _draw_arrival() -> void:
	var amount := _progress()
	var point := Vector2(_body_x, -31.0)
	var color := Color(HAZE, sin(amount * PI) * 0.51)
	draw_arc(point, 47.0 + amount * 87.0, 0.0, TAU, 45, color, 2.1, true)
	draw_arc(point, 66.0 + amount * 56.0, 0.0, TAU, 39, Color(color, color.a * 0.49), 1.2, true)


func _draw_fragments() -> void:
	var amount := _progress()
	var final := _phase == Phase.COLLAPSE
	var strength := 1.0 - amount
	var origin := Vector2(_body_x, -CROWN_HEIGHT)
	var spread := 116.0 if final else 49.0
	var count := 26 if final else 11
	draw_arc(origin, 15.0 + amount * spread, 0.0, TAU, 38, Color(VULNERABLE, strength * 0.67), 2.2, true)
	for index in range(count):
		var angle := TAU * float(index) / float(count) + sin(float(index)) * 0.22
		var ray := Vector2.from_angle(angle)
		var point := origin + ray * (12.0 + amount * spread * (0.51 + float(index % 5) * 0.15))
		point.y -= amount * (26.0 if final else 5.0)
		var spike := ray * (8.0 - amount * 4.0)
		var side := spike.orthogonal() * 0.36
		draw_colored_polygon(PackedVector2Array([point - side, point + spike, point + side, point - spike * 0.55]),
			Color(FLASH if index % 3 == 0 else VULNERABLE, strength * 0.87))


func _draw_aura(tint: Color, fade: float) -> void:
	var core := Vector2(0.0, -41.0)
	var pulse := 0.84 + sin(_time * 5.6) * 0.16
	for ring in range(5, 0, -1):
		draw_circle(core, 37.0 + float(ring) * 10.0, Color(tint, 0.023 * float(6 - ring) * fade * pulse))
	for mote in range(9):
		var phase := fposmod(_time * (0.35 + float(mote % 4) * 0.06) + float(mote) * 0.136, 1.0)
		var x := sin(float(mote) * 6.2 + _time * 1.3) * (54.0 + phase * 16.0)
		var point := Vector2(x, 8.0 - phase * 102.0)
		draw_circle(point, 1.3 + float(mote % 3) * 0.6, Color(tint, sin(phase * PI) * fade * 0.66))


func _draw_antler(side: float, tint: Color, fade: float) -> void:
	var stem := PackedVector2Array([Vector2(side * 21.0, -61.0), Vector2(side * 40.0, -79.0),
		Vector2(side * 51.0, -91.0), Vector2(side * 54.0, -105.0), Vector2(side * 64.0, -115.0)])
	var outer := PackedVector2Array([Vector2(side * 42.0, -81.0), Vector2(side * 61.0, -86.0),
		Vector2(side * 76.0, -100.0)])
	var inner := PackedVector2Array([Vector2(side * 49.0, -91.0), Vector2(side * 36.0, -104.0),
		Vector2(side * 35.0, -117.0)])
	draw_polyline(stem, Color(INK, fade), 7.0, true)
	draw_polyline(stem, Color(METAL.lerp(tint, 0.50), fade), 3.5, true)
	draw_polyline(outer, Color(INK, fade), 6.3, true)
	draw_polyline(outer, Color(METAL.lerp(tint, 0.41), fade), 2.7, true)
	draw_polyline(inner, Color(INK, fade), 4.8, true)
	draw_polyline(inner, Color(METAL.lerp(tint, 0.34), fade), 1.9, true)
	draw_circle(stem[stem.size() - 1], 2.8, Color(tint, 0.9 * fade))
	draw_circle(outer[outer.size() - 1], 1.8, Color(tint, 0.77 * fade))


func _draw_mantle(tint: Color, fade: float) -> void:
	var flutter := sin(_time * 5.65) * 4.0
	_shape([
		Vector2(-55.0, -28.0), Vector2(-39.0, -58.0), Vector2(-22.0, -66.0), Vector2(27.0, -66.0),
		Vector2(47.0, -51.0), Vector2(62.0, -25.0), Vector2(59.0, -4.0), Vector2(41.0, -13.0),
		Vector2(32.0, 12.0 + flutter), Vector2(17.0, 4.0), Vector2(0.0, 16.0 - flutter),
		Vector2(-16.0, 4.0), Vector2(-34.0, 13.0 - flutter), Vector2(-38.0, -10.0), Vector2(-60.0, -3.0),
	], Color(SHADE, fade), Color(INK, fade), 3.0)
	_shape([
		Vector2(-46.0, -25.0), Vector2(-33.0, -50.0), Vector2(-15.0, -55.0), Vector2(25.0, -55.0),
		Vector2(50.0, -27.0), Vector2(42.0, -19.0), Vector2(24.0, -30.0), Vector2(19.0, -8.0),
		Vector2(0.0, 3.0), Vector2(-19.0, -9.0), Vector2(-25.0, -28.0), Vector2(-31.0, -15.0),
	], Color(BODY, fade))
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(side * 19.0, -47.0), Vector2(side * 34.0, -41.0),
			Vector2(side * 45.0, -26.0), Vector2(side * 39.0, -18.0), Vector2(side * 26.0, -24.0)]),
			Color(STONE.lerp(tint, 0.28), fade), 2.0, true)
		draw_line(Vector2(side * 18.0, -14.0), Vector2(side * 12.0, -4.0), Color(tint, 0.53 * fade), 1.5, true)
	_shape([Vector2(0.0, -21.0), Vector2(8.0, -12.0), Vector2(0.0, -4.0), Vector2(-8.0, -12.0)],
		Color(tint, 0.70 * fade), Color(INK, fade), 1.5)


func _draw_mask(tint: Color, fade: float) -> void:
	_shape([
		Vector2(-29.0, -62.0), Vector2(-22.0, -75.0), Vector2(-8.0, -78.0), Vector2(0.0, -73.0),
		Vector2(8.0, -78.0), Vector2(22.0, -75.0), Vector2(29.0, -62.0), Vector2(24.0, -41.0),
		Vector2(13.0, -30.0), Vector2(0.0, -24.0), Vector2(-13.0, -30.0), Vector2(-24.0, -41.0),
	], Color(STONE, fade), Color(INK, fade), 2.6)
	_shape([
		Vector2(-22.0, -59.0), Vector2(-10.0, -63.0), Vector2(0.0, -57.0), Vector2(10.0, -63.0),
		Vector2(22.0, -59.0), Vector2(18.0, -42.0), Vector2(0.0, -31.0), Vector2(-18.0, -42.0),
	], Color(INK, fade))
	for side: float in [-1.0, 1.0]:
		_shape([Vector2(side * 20.0, -56.0), Vector2(side * 10.0, -56.0), Vector2(side * 4.0, -50.0),
			Vector2(side * 14.0, -49.0), Vector2(side * 19.0, -52.0)], Color(tint, fade))
		draw_line(Vector2(side * 19.0, -68.0), Vector2(side * 9.0, -70.0), Color(METAL, 0.72 * fade), 1.5, true)
	var spike: Array[Vector2] = [Vector2(0.0, -72.0), Vector2(6.0, -65.0), Vector2(0.0, -57.0), Vector2(-6.0, -65.0)]
	_shape(spike, Color(tint, 0.94 * fade), Color(INK, fade), 1.3)
	_shape([Vector2(0.0, -69.0), Vector2(2.4, -65.0), Vector2(0.0, -62.0), Vector2(-2.4, -65.0)],
		Color(FLASH.lerp(tint, 0.35), fade))


func _draw_opening() -> void:
	var crown := Vector2(_body_x, -CROWN_HEIGHT)
	var pulse := 0.58 + sin(_time * 10.5) * 0.24
	var advance := fposmod(_time * 1.7, 1.0)
	draw_arc(crown, 15.0 + advance * 16.0, 0.05, TAU - 0.05, 28, Color(VULNERABLE, 0.72 * (1.0 - advance)), 1.7, true)
	draw_arc(crown, 12.0, 0.0, TAU, 22, Color(VULNERABLE, pulse), 1.4, true)
	var arrow := crown + Vector2(0.0, -53.0 + sin(_time * 7.0) * 4.0)
	draw_polyline(PackedVector2Array([arrow + Vector2(-10.0, -6.0), arrow + Vector2(0.0, 4.0),
		arrow + Vector2(10.0, -6.0)]), Color(VULNERABLE, 0.78), 2.4, true)


func _shape(points: Array[Vector2], fill: Color, outline := Color.TRANSPARENT, width := 0.0) -> void:
	var shape := PackedVector2Array(points)
	draw_colored_polygon(shape, fill)
	if width > 0.0:
		shape.append(shape[0])
		draw_polyline(shape, outline, width, true)
