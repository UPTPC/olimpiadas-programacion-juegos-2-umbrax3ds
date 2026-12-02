@tool
extends CharacterBody2D

# Sombra terrestre. La escena contiene la colisión y la partida resuelve los pisotones.
const HITBOX_SIZE := Vector2(36.0, 28.0)
const DISSOLVE_DURATION := 0.29
const DRAW_MARGIN := 64.0

const INK := Color("202036")
const BODY := Color("745589")
const SHADE := Color("483a64")
const EDGE := Color("b68eab")
const EYE := Color("ffe1a3")

@export_range(0.0, 300.0, 1.0) var patrol_speed := 74.0
@export_range(200.0, 3500.0, 1.0) var gravity := 1500.0

var patrol_left := -INF
var patrol_right := INF
var active := true
var defeated := false

@onready var _body: CollisionShape2D = $Cuerpo
@onready var _body_rectangle := _body.shape as RectangleShape2D

var _direction := -1.0
var _animation_time := 0.0
var _dissolve_left := 0.0


func _ready() -> void:
	_animation_time = fposmod(global_position.x * 0.019, TAU)


func hitbox() -> Rect2:
	var size := _body_rectangle.size if _body_rectangle != null else HITBOX_SIZE
	return Rect2(_body.global_position - size * 0.5, size)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not active:
		return
	if defeated:
		if not visible:
			return
		_dissolve_left = maxf(0.0, _dissolve_left - delta)
		if _dissolve_left == 0.0:
			hide()
		else:
			_redraw_in_view()
		return

	_animation_time += delta
	if global_position.x <= patrol_left:
		_direction = 1.0
	elif global_position.x >= patrol_right:
		_direction = -1.0
	# Los extremos son globales. Un recorrido de ancho cero deja una sombra quieta.
	velocity.x = _direction * patrol_speed if patrol_right > patrol_left else 0.0
	velocity.y = minf(velocity.y + gravity * delta, 780.0)
	move_and_slide()
	if is_on_wall():
		_direction = -_direction
	_redraw_in_view()


func _redraw_in_view() -> void:
	# Solo se omite el dibujo. Posición, colisiones y reloj siguen actualizándose.
	if get_viewport_rect().grow(DRAW_MARGIN).has_point(get_global_transform_with_canvas().origin):
		queue_redraw()


func defeat() -> void:
	if defeated:
		return
	defeated = true
	_dissolve_left = DISSOLVE_DURATION
	velocity = Vector2.ZERO
	# La sombra sigue como nodo para poder reaparecer cuando se reinicie el nivel.
	collision_layer = 0
	_redraw_in_view()


func reset_at(where: Vector2) -> void:
	global_position = where
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	_direction = -1.0
	defeated = false
	_dissolve_left = 0.0
	collision_layer = 4
	show()
	queue_redraw()


func _draw() -> void:
	# Silueta animada en coordenadas locales, con la sombra pegada al suelo.
	if defeated:
		_draw_dissolve()
		return

	var wave := sin(_animation_time * 8.0)
	var bob := -1.5 + 1.3 * wave
	var shadow := Color(0.05, 0.06, 0.12, 0.30)
	draw_line(Vector2(-10.0, 13.0), Vector2(10.0, 13.0), shadow, 3.0, true)
	_draw_tracks(wave)
	draw_set_transform(Vector2(0.0, bob), _direction * 0.045, Vector2(_direction, 1.0))
	_draw_bramble(wave)
	_draw_face()
	draw_set_transform(Vector2.ZERO)


func _draw_tracks(wave: float) -> void:
	var phase := fposmod(_animation_time * 3.0, 1.0)
	var faded := Color(0.45, 0.37, 0.56, 0.43 * (1.0 - phase))
	var origin := Vector2(-_direction * (13.0 + phase * 12.0), 6.0 - phase * 8.0)
	draw_line(origin, origin - Vector2(_direction * 5.0, 1.0), faded, 2.0, true)
	draw_circle(Vector2(-_direction * (20.0 + phase * 7.0), -4.0 + wave * 2.0), 1.4, faded)


func _draw_bramble(wave: float) -> void:
	var silhouette := PackedVector2Array([
		Vector2(-18.0, 4.0), Vector2(-14.0, -1.0), Vector2(-17.0, -8.0),
		Vector2(-9.0, -6.0), Vector2(-7.0, -13.0), Vector2(-10.0, -20.0 + wave),
		Vector2(-2.0, -15.0), Vector2(4.0, -15.0), Vector2(11.0, -19.0 - wave),
		Vector2(10.0, -10.0), Vector2(16.0, -5.0), Vector2(18.0, 2.0),
		Vector2(15.0, 8.0), Vector2(8.0, 12.0), Vector2(4.0, 9.0),
		Vector2(-2.0, 13.0), Vector2(-8.0, 9.0), Vector2(-14.0, 11.0),
	])
	draw_colored_polygon(silhouette, SHADE)
	silhouette.append(silhouette[0])
	draw_polyline(silhouette, INK, 2.2, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13.0, 4.0), Vector2(-10.0, -1.0), Vector2(-8.0, -6.0),
		Vector2(-3.0, -12.0), Vector2(5.0, -12.0), Vector2(12.0, -6.0),
		Vector2(16.0, 0.0), Vector2(14.0, 5.0), Vector2(9.0, 8.0),
		Vector2(2.0, 7.0), Vector2(-5.0, 9.0), Vector2(-8.0, 5.0),
	]), BODY)
	draw_polyline(PackedVector2Array([
		Vector2(-11.0, 1.0), Vector2(-7.0, -7.0), Vector2(-3.0, -12.0), Vector2(3.0, -12.0),
	]), EDGE, 1.2, true)
	draw_circle(Vector2(-7.0, 3.0), 1.0, EDGE)
	draw_circle(Vector2(-4.3, 5.7), 0.8, EDGE)


func _draw_face() -> void:
	var center := Vector2(7.0, -2.0)
	draw_circle(center, 8.4, Color(1.0, 0.64, 0.46, 0.10))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-6.0, -3.0), center + Vector2(-1.5, -2.1),
		center + Vector2(5.0, -5.0), center + Vector2(5.2, 1.0),
		center + Vector2(2.0, 4.1), center + Vector2(-2.6, 4.0),
		center + Vector2(-5.4, 1.8),
	]), EYE)
	draw_line(center + Vector2(1.5, -2.6), center + Vector2(2.0, 2.5), INK, 2.4, true)
	draw_circle(center + Vector2(-1.7, 0.0), 1.1, Color("fff5c9"))


func _draw_dissolve() -> void:
	var age := 1.0 - _dissolve_left / DISSOLVE_DURATION
	var opacity := 1.0 - age
	var arc_color := Color(0.89, 0.65, 0.89, opacity * 0.64)
	draw_arc(Vector2.ZERO, 8.0 + age * 28.0, 0.3, TAU - 0.25, 22, arc_color, 1.5, true)
	for index in range(9):
		var angle := TAU * float(index) / 9.0
		var direction := Vector2.from_angle(angle)
		var point := direction * (5.0 + age * (20.0 + float(index % 3) * 7.0))
		point.y -= age * 9.0
		draw_circle(point, 1.0 + opacity * 1.7, Color(0.77, 0.50, 0.83, opacity))
