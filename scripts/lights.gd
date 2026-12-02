extends Node2D

const GOLD := Color("ffcf78")
const PALE := Color("fff2b8")
const AQUA := Color("91f4de")
const ACTIVE_MARGIN := 660.0
const CAMERA_CELL_WIDTH := 192.0
const BURST_DURATION := 0.58

var locations: Array[Vector2]
var found: Dictionary
var dash_lanterns: Array[Vector2]
var guides: Array[Vector2]
var resting_lanterns: Dictionary
var checkpoint := Vector2.ZERO
var goal := Vector2.ZERO
var campsite := Vector2.ZERO
var checkpoint_lit := false:
	set(value):
		if checkpoint_lit == value:
			return
		checkpoint_lit = value
		if is_instance_valid(_checkpoint_lamp):
			_configure_lamp_glow(_checkpoint_halo, checkpoint_lit)
			_checkpoint_lamp.queue_redraw()
var beacon_lit := false:
	set(value):
		if beacon_lit == value:
			return
		beacon_lit = value
		if is_instance_valid(_goal_art):
			_goal_art.queue_redraw()
			_beam.visible = lighthouse_goal and beacon_lit
var lighthouse_goal := false
var camera_x := 576.0
var animate := true

var _time := 0.0
var _bursts: Array[Dictionary] = []
var _halo: GradientTexture2D
var _camp_halo: Sprite2D
var _checkpoint_lamp: Node2D
var _checkpoint_halo: Sprite2D
var _goal_art: Node2D
var _beam: Node2D
var _light_art: Node2D
var _burst_art: Node2D
var _near_fireflies: Array[int] = []
var _near_dash_lanterns: Array[int] = []
var _culling_cell := -1
var _had_light_effects := false


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.2, 0.52, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.48),
		Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	_halo = GradientTexture2D.new()
	_halo.gradient = gradient
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.width = 128
	_halo.height = 128
	_prepare_art.call_deferred()


func _prepare_art() -> void:
	# Partida entrega las posiciones después de que este nodo entra al árbol.
	var camp_lamp := _art_at(campsite)
	camp_lamp.draw.connect(_draw_lantern.bind(camp_lamp, true))
	_camp_halo = _lamp_glow(camp_lamp, true)
	_checkpoint_lamp = _art_at(checkpoint + Vector2(0, 20))
	_checkpoint_lamp.draw.connect(_draw_checkpoint)
	_checkpoint_halo = _lamp_glow(_checkpoint_lamp, checkpoint_lit)
	_beam = _art_at(goal + Vector2(0, -204))
	_beam.draw.connect(_draw_beam)
	_beam.visible = lighthouse_goal and beacon_lit
	_goal_art = _art_at(goal + Vector2(0, 20))
	_goal_art.draw.connect(_draw_goal)
	_light_art = _art_at(Vector2.ZERO)
	_light_art.draw.connect(_draw_light_effects)
	for guide in guides:
		var sign_art := _art_at(guide)
		sign_art.draw.connect(_draw_sign.bind(sign_art))
	_burst_art = _art_at(Vector2.ZERO)
	_burst_art.draw.connect(_draw_bursts)


func _art_at(origin: Vector2) -> Node2D:
	var canvas := Node2D.new()
	canvas.position = origin
	add_child(canvas)
	return canvas


func _lamp_glow(parent: Node2D, lit: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _halo
	sprite.position = Vector2(14, -65)
	sprite.show_behind_parent = true
	parent.add_child(sprite)
	_configure_lamp_glow(sprite, lit)
	return sprite


func _configure_lamp_glow(sprite: Sprite2D, lit: bool) -> void:
	var diameter := 138.0 if lit else 60.0
	sprite.scale = Vector2.ONE * diameter / _halo.get_size()
	sprite.modulate = Color(GOLD, 0.40) if lit else Color("75c2c038")


func _process(delta: float) -> void:
	if not animate or _light_art == null:
		return
	_time += delta
	# El halo respira cambiando la opacidad. No hay que redibujar el poste ni el cristal.
	if absf(campsite.x - camera_x) < 710.0:
		_camp_halo.modulate.a = 0.40 + 0.04 * sin(_time * 5.0)
	if checkpoint_lit and absf(checkpoint.x - camera_x) < 710.0:
		_checkpoint_halo.modulate.a = 0.40 + 0.04 * sin(_time * 5.0)
	_update_culling()
	var has_light_effects := (
		not _near_dash_lanterns.is_empty()
		or (not _near_fireflies.is_empty() and found.size() < locations.size())
	)
	if has_light_effects or _had_light_effects:
		_light_art.queue_redraw()
	_had_light_effects = has_light_effects
	if _beam.visible and absf(goal.x - camera_x) < 1110.0:
		_beam.queue_redraw()
	if not _bursts.is_empty():
		for index in range(_bursts.size() - 1, -1, -1):
			if _time - float(_bursts[index].time) > BURST_DURATION:
				_bursts.remove_at(index)
		_burst_art.queue_redraw()


func _update_culling() -> void:
	# Solo se revisa el mapa entero al entrar en otro tramo de cámara.
	# La lista conserva un margen extra y cada efecto comprueba el encuadre real al dibujarse.
	var cell := floori(camera_x / CAMERA_CELL_WIDTH)
	if cell == _culling_cell:
		return
	_culling_cell = cell
	var first_x := cell * CAMERA_CELL_WIDTH - ACTIVE_MARGIN
	var last_x := (cell + 1) * CAMERA_CELL_WIDTH + ACTIVE_MARGIN
	_near_fireflies = _indices_inside(locations, first_x, last_x)
	_near_dash_lanterns = _indices_inside(dash_lanterns, first_x, last_x)


func _indices_inside(points: Array[Vector2], first_x: float, last_x: float) -> Array[int]:
	var indices: Array[int] = []
	for index in range(points.size()):
		if points[index].x >= first_x and points[index].x <= last_x:
			indices.append(index)
	return indices


func light_position(index: int) -> Vector2:
	return locations[index] + Vector2(0, sin(_time * 3.4 + index * 1.62) * 4.5)


func burst(point: Vector2, tint := GOLD) -> void:
	_bursts.append({"point": point, "time": _time, "tint": tint})


func clear_bursts() -> void:
	_bursts.clear()
	if is_instance_valid(_burst_art):
		_burst_art.queue_redraw()


func _draw_checkpoint() -> void:
	_draw_lantern(_checkpoint_lamp, checkpoint_lit)


func _draw_goal() -> void:
	# Godot conserva estos comandos. Solo se regeneran al encender o apagar el faro.
	if lighthouse_goal:
		_draw_lighthouse(_goal_art)
	else:
		_draw_trail_end(_goal_art)


func _draw_light_effects() -> void:
	for index in _near_fireflies:
		if not found.has(index) and absf(locations[index].x - camera_x) < ACTIVE_MARGIN:
			_draw_firefly(light_position(index), index)
	for index in _near_dash_lanterns:
		if absf(dash_lanterns[index].x - camera_x) < ACTIVE_MARGIN:
			_draw_dash_lantern(dash_lanterns[index], resting_lanterns.has(index))


func _draw_sign(canvas: Node2D) -> void:
	var sign := Vector2(0, -18)
	canvas.draw_line(sign + Vector2(0, 6), Vector2(0, 16), Color("45605c"), 3, true)
	canvas.draw_rect(Rect2(sign - Vector2(9, 7), Vector2(18, 14)), Color("29424c"))
	canvas.draw_line(sign + Vector2(-4, 0), sign + Vector2(4, 0), Color("dbb676"), 1.25, true)
	canvas.draw_line(sign + Vector2(1, -3), sign + Vector2(4, 0), Color("dbb676"), 1.25, true)


func _draw_bursts() -> void:
	for effect in _bursts:
		var origin: Vector2 = effect.point
		if absf(origin.x - camera_x) > ACTIVE_MARGIN:
			continue
		var age := clampf((_time - float(effect.time)) / BURST_DURATION, 0.0, 1.0)
		for mote in range(8):
			var direction := Vector2.from_angle(mote * TAU / 8.0 + origin.x * 0.041)
			var point := origin + direction * age * (22.0 + float(mote % 3) * 8.0)
			_burst_art.draw_circle(point, 2.7 * (1.0 - age) + 0.4, Color(effect.tint, 1.0 - age), true)


func _draw_dash_lantern(anchor: Vector2, resting: bool) -> void:
	var point := anchor + Vector2(0, sin(_time * 3.2 + anchor.x) * 3.3)
	var shade := Color("517a80") if resting else AQUA
	if not resting:
		_glow(_light_art, point, 82, AQUA, 0.55)
	_light_art.draw_arc(point, 15, _time * 1.45, _time * 1.45 + 2.6, 18, shade, 1.4, true)
	_light_art.draw_arc(point, 15, _time * 1.45 + PI, _time * 1.45 + PI + 2.6, 18, shade, 1.4, true)
	_diamond(_light_art, point, Vector2(6, 9), Color(shade, 0.85))
	_diamond(_light_art, point, Vector2(2, 5), Color("e5fff5") if not resting else Color("526d77"))


func _draw_firefly(point: Vector2, index: int) -> void:
	var flicker := 0.76 + sin(_time * 5.5 + index * 2.2) * 0.2
	_glow(_light_art, point, 26, GOLD, flicker * 0.63)
	var wing := 4.8 + sin(_time * 21.0 + index) * 2.6
	_light_art.draw_line(point + Vector2(-wing, -4), point + Vector2(-2, -1), Color(PALE, 0.8), 1.5, true)
	_light_art.draw_line(point + Vector2(wing, -4), point + Vector2(2, -1), Color(PALE, 0.8), 1.5, true)
	_diamond(_light_art, point, Vector2(3.7, 5.0), PALE)
	var trail := point + Vector2(cos(_time * 1.9 + index) * 13.0, 7.0)
	_light_art.draw_circle(trail, 1.3, Color(GOLD, flicker * 0.55), true)


func _draw_lantern(canvas: Node2D, lit: bool) -> void:
	var lamp := Vector2(14, -65)
	canvas.draw_line(Vector2(-1, 0), Vector2(-1, -80), Color("172d35"), 8.0, true)
	canvas.draw_line(Vector2(-4, -2), Vector2(-4, -78), Color("466962"), 2.0, true)
	canvas.draw_line(Vector2(-3, -79), Vector2(15, -79), Color("3b605f"), 4.0, true)
	canvas.draw_line(lamp + Vector2(0, -7), lamp + Vector2(0, -15), Color("3b605f"), 3.0, true)
	_draw_lantern_glass(canvas, lamp, Vector2(7, 10), lit)
	canvas.draw_line(Vector2(-9, -2), Vector2(8, -2), Color("77958a"), 2.0, true)


func _draw_trail_end(canvas: Node2D) -> void:
	var lamp := Vector2(0, -94)
	for side in [-1.0, 1.0]:
		var post := Vector2(42.0 * float(side), 0)
		var corner := post + Vector2(-4 * float(side), -73)
		canvas.draw_line(post, corner, Color("253c46"), 17, true)
		canvas.draw_line(corner, lamp, Color("37565b"), 15, true)
		canvas.draw_line(post - Vector2(4, 0), corner - Vector2(4, 0), Color("57767a"), 2, true)
		canvas.draw_line(post + Vector2(-12, -3), post + Vector2(12, -3), Color("426367"), 4, true)
	_glow(canvas, lamp, 131, GOLD, 0.43)
	_diamond(canvas, lamp, Vector2(8, 10), PALE)
	canvas.draw_polyline(PackedVector2Array([lamp + Vector2(-8, 23), lamp + Vector2(6, 30),
		lamp + Vector2(-8, 37)]), GOLD, 2.0, true)


func _draw_beam() -> void:
	var sweep := sin(_time * 0.75) * 46.0
	for side in [-1.0, 1.0]:
		var tip := Vector2(485 * float(side), sweep * float(side) - 51)
		var beam := PackedVector2Array([Vector2(0, -5), tip + Vector2(0, -54),
			tip + Vector2(0, 53), Vector2(0, 5)])
		_beam.draw_polygon(beam, PackedColorArray([Color(GOLD, 0.26), Color(GOLD, 0.0),
			Color(GOLD, 0.0), Color(GOLD, 0.16)]))


func _draw_lighthouse(canvas: Node2D) -> void:
	var base := Vector2.ZERO
	var lamp := Vector2(0, -224)
	_glow(canvas, lamp, 270 if beacon_lit else 175, GOLD, 0.71 if beacon_lit else 0.25)
	var body := PackedVector2Array([base + Vector2(-58, 0), base + Vector2(-34, -204),
		base + Vector2(34, -204), base + Vector2(58, 0)])
	canvas.draw_polygon(body, PackedColorArray([Color("1b3640"), Color("34545a"), Color("213c47"), Color("122731")]))
	canvas.draw_polyline(body, Color("57827f"), 2.0, true)
	for row in range(9):
		var inset := row * 2.3
		var step := Vector2(0.0, -13.0 - row * 20.0)
		canvas.draw_line(base + step + Vector2(-55 + inset, 0), base + step + Vector2(55 - inset, 0), Color("152e37a5"), 1.5, true)
		var seam_x := -16 if row % 2 == 0 else 17
		canvas.draw_line(base + step + Vector2(seam_x, 0), base + step + Vector2(seam_x, 12), Color("152e37a5"), 1.2, true)
	for row in range(2):
		var slit := base + Vector2(0, -83.0 - row * 54.0)
		canvas.draw_rect(Rect2(slit - Vector2(4, 13), Vector2(8, 22)), Color("102633"))
		canvas.draw_line(slit - Vector2(4, 13), slit + Vector2(-4, 9), Color("527876"), 1.5, true)
	canvas.draw_circle(base + Vector2(0, -34), 17.0, Color("0e202a"), true)
	canvas.draw_rect(Rect2(base + Vector2(-17, -34), Vector2(34, 34)), Color("0e202a"))
	canvas.draw_line(base + Vector2(8, -19), base + Vector2(8, -16), GOLD, 2.0, true)
	var balcony := base + Vector2(-48, -205)
	canvas.draw_rect(Rect2(balcony, Vector2(96, 8)), Color("406565"))
	canvas.draw_line(balcony + Vector2(0, -9), balcony + Vector2(96, -9), Color("597978"), 2.0, true)
	for rail in range(7):
		var post := balcony + Vector2(rail * 16, -9)
		canvas.draw_line(post, post + Vector2(0, 9), Color("597978"), 1.0, true)
	canvas.draw_circle(lamp, 23.0, Color("0c222d"), true)
	_draw_lantern_glass(canvas, lamp, Vector2(24, 20), beacon_lit)
	canvas.draw_line(lamp + Vector2(-8, -19), lamp + Vector2(-8, 19), Color("4d5444"), 2.0, true)
	canvas.draw_line(lamp + Vector2(8, -19), lamp + Vector2(8, 19), Color("4d5444"), 2.0, true)
	var roof := PackedVector2Array([lamp + Vector2(-40, -19), lamp + Vector2(-29, -24),
		lamp + Vector2(0, -48), lamp + Vector2(29, -24), lamp + Vector2(40, -19)])
	canvas.draw_colored_polygon(roof, Color("173744"))
	canvas.draw_polyline(roof, Color("608680"), 2.0, true)
	canvas.draw_line(lamp + Vector2(0, -48), lamp + Vector2(0, -57), Color("7f9b8d"), 2.0, true)
	if beacon_lit:
		_glow(canvas, lamp, 80, PALE, 0.84)


func _draw_lantern_glass(canvas: Node2D, point: Vector2, extents: Vector2, lit: bool) -> void:
	var glass := Rect2(point - extents, extents * 2.0)
	canvas.draw_rect(glass, Color("ffd98d") if lit else Color("2d4f54"))
	canvas.draw_rect(glass.grow(1), Color("537570"), false, 2.0)
	canvas.draw_rect(Rect2(point - extents * 0.45, extents * 0.9), Color("fff0bb") if lit else Color("42676a"))


func _glow(canvas: Node2D, point: Vector2, diameter: float, color: Color, alpha: float) -> void:
	var size := Vector2.ONE * diameter
	canvas.draw_texture_rect(_halo, Rect2(point - size * 0.5, size), false, Color(color, alpha))


func _diamond(canvas: Node2D, point: Vector2, size: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([point + Vector2(0, -size.y), point + Vector2(size.x, 0),
		point + Vector2(0, size.y), point + Vector2(-size.x, 0)]), color)
