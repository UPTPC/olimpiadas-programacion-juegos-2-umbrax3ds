extends Node2D

const GOLD := Color("ffcf78")
const PALE := Color("fff2b8")
const AQUA := Color("91f4de")

var locations: Array[Vector2]
var found: Dictionary
var dash_lanterns: Array[Vector2]
var guides: Array[Vector2]
var resting_lanterns: Dictionary
var checkpoint := Vector2.ZERO
var goal := Vector2.ZERO
var campsite := Vector2.ZERO
var checkpoint_lit := false
var beacon_lit := false
var lighthouse_goal := false
var camera_x := 576.0
var animate := true

var _time := 0.0
var _bursts: Array[Dictionary] = []
var _halo: GradientTexture2D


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


func _process(delta: float) -> void:
	if animate:
		_time += delta
		for index in range(_bursts.size() - 1, -1, -1):
			if _time - float(_bursts[index].time) > 0.58:
				_bursts.remove_at(index)
	queue_redraw()


func light_position(index: int) -> Vector2:
	return locations[index] + Vector2(0, sin(_time * 3.4 + index * 1.62) * 4.5)


func burst(point: Vector2, tint := GOLD) -> void:
	_bursts.append({"point": point, "time": _time, "tint": tint})


func clear_bursts() -> void:
	_bursts.clear()


func _draw() -> void:
	if absf(campsite.x - camera_x) < 710:
		_draw_lantern(campsite, true)
	if absf(checkpoint.x - camera_x) < 710:
		_draw_lantern(checkpoint + Vector2(0, 20), checkpoint_lit)
	if absf(goal.x - camera_x) < 870:
		if lighthouse_goal:
			_draw_lighthouse(goal + Vector2(0, 20))
		else:
			_draw_trail_end(goal + Vector2(0, 20))
	for index in locations.size():
		if not found.has(index) and absf(locations[index].x - camera_x) < 660:
			_draw_firefly(light_position(index), index)
	for index in dash_lanterns.size():
		if absf(dash_lanterns[index].x - camera_x) < 660:
			_draw_dash_lantern(dash_lanterns[index], resting_lanterns.has(index))
	for marker in guides:
		if absf(marker.x - camera_x) < 650.0:
			var point := marker + Vector2(0, -18)
			draw_line(point + Vector2(0, 6), marker + Vector2(0, 16), Color("45605c"), 3, true)
			draw_rect(Rect2(point - Vector2(9, 7), Vector2(18, 14)), Color("29424c"))
			draw_line(point + Vector2(-4, 0), point + Vector2(4, 0), Color("dbb676"), 1.25, true)
			draw_line(point + Vector2(1, -3), point + Vector2(4, 0), Color("dbb676"), 1.25, true)
	for effect in _bursts:
		var age := (_time - float(effect.time)) / 0.58
		var origin: Vector2 = effect.point
		for mote in range(8):
			var direction := Vector2.from_angle(mote * TAU / 8.0 + origin.x * 0.041)
			var point := origin + direction * age * (22.0 + float(mote % 3) * 8.0)
			draw_circle(point, 2.7 * (1.0 - age) + 0.4, Color(effect.tint, 1.0 - age), true)


func _draw_dash_lantern(anchor: Vector2, resting: bool) -> void:
	var point := anchor + Vector2(0, sin(_time * 3.2 + anchor.x) * 3.3)
	var shade := Color("517a80") if resting else AQUA
	if not resting:
		_glow(point, 82, AQUA, 0.55)
	draw_arc(point, 15, _time * 1.45, _time * 1.45 + 2.6, 18, shade, 1.4, true)
	draw_arc(point, 15, _time * 1.45 + PI, _time * 1.45 + PI + 2.6, 18, shade, 1.4, true)
	_diamond(point, Vector2(6, 9), Color(shade, 0.85))
	_diamond(point, Vector2(2, 5), Color("e5fff5") if not resting else Color("526d77"))


func _draw_firefly(point: Vector2, index: int) -> void:
	var flicker := 0.76 + sin(_time * 5.5 + index * 2.2) * 0.2
	_glow(point, 26, GOLD, flicker * 0.63)
	var wing := 4.8 + sin(_time * 21.0 + index) * 2.6
	draw_line(point + Vector2(-wing, -4), point + Vector2(-2, -1), Color(PALE, 0.8), 1.5, true)
	draw_line(point + Vector2(wing, -4), point + Vector2(2, -1), Color(PALE, 0.8), 1.5, true)
	_diamond(point, Vector2(3.7, 5.0), PALE)
	var trail := point + Vector2(cos(_time * 1.9 + index) * 13.0, 7.0)
	draw_circle(trail, 1.3, Color(GOLD, flicker * 0.55), true)


func _draw_lantern(base: Vector2, lit: bool) -> void:
	var lamp := base + Vector2(14, -65)
	draw_line(base + Vector2(-1, 0), base + Vector2(-1, -80), Color("172d35"), 8.0, true)
	draw_line(base + Vector2(-4, -2), base + Vector2(-4, -78), Color("466962"), 2.0, true)
	draw_line(base + Vector2(-3, -79), base + Vector2(15, -79), Color("3b605f"), 4.0, true)
	draw_line(lamp + Vector2(0, -7), lamp + Vector2(0, -15), Color("3b605f"), 3.0, true)
	if lit:
		_glow(lamp, 138, GOLD, 0.40 + 0.04 * sin(_time * 5.0))
	else:
		_glow(lamp, 60, Color("75c2c0"), 0.22)
	_draw_lantern_glass(lamp, Vector2(7, 10), lit)
	draw_line(base + Vector2(-9, -2), base + Vector2(8, -2), Color("77958a"), 2.0, true)


func _draw_trail_end(base: Vector2) -> void:
	var lamp := base + Vector2(0, -94)
	for side in [-1.0, 1.0]:
		var post := base + Vector2(42.0 * float(side), 0)
		var corner := post + Vector2(-4 * float(side), -73)
		draw_line(post, corner, Color("253c46"), 17, true)
		draw_line(corner, lamp, Color("37565b"), 15, true)
		draw_line(post - Vector2(4, 0), corner - Vector2(4, 0), Color("57767a"), 2, true)
		draw_line(post + Vector2(-12, -3), post + Vector2(12, -3), Color("426367"), 4, true)
	_glow(lamp, 131, GOLD, 0.43)
	_diamond(lamp, Vector2(8, 10), PALE)
	draw_polyline(PackedVector2Array([lamp + Vector2(-8, 23), lamp + Vector2(6, 30),
		lamp + Vector2(-8, 37)]), GOLD, 2.0, true)


func _draw_lighthouse(base: Vector2) -> void:
	var lamp := base + Vector2(0, -224)
	if beacon_lit:
		var sweep := sin(_time * 0.75) * 46.0
		for side in [-1.0, 1.0]:
			var tip := lamp + Vector2(485 * float(side), sweep * float(side) - 51)
			var beam := PackedVector2Array([lamp + Vector2(0, -5), tip + Vector2(0, -54),
				tip + Vector2(0, 53), lamp + Vector2(0, 5)])
			draw_polygon(beam, PackedColorArray([Color(GOLD, 0.26), Color(GOLD, 0.0),
				Color(GOLD, 0.0), Color(GOLD, 0.16)]))
		_glow(lamp, 270, GOLD, 0.71)
	else:
		_glow(lamp, 175, GOLD, 0.25)
	var body := PackedVector2Array([base + Vector2(-58, 0), base + Vector2(-34, -204),
		base + Vector2(34, -204), base + Vector2(58, 0)])
	draw_polygon(body, PackedColorArray([Color("1b3640"), Color("34545a"), Color("213c47"), Color("122731")]))
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3]]), Color("57827f"), 2.0, true)
	for row in range(9):
		var inset := row * 2.3
		var step := Vector2(0.0, -13.0 - row * 20.0)
		draw_line(base + step + Vector2(-55 + inset, 0), base + step + Vector2(55 - inset, 0), Color("152e37a5"), 1.5, true)
		var seam_x := -16 if row % 2 == 0 else 17
		draw_line(base + step + Vector2(seam_x, 0), base + step + Vector2(seam_x, 12), Color("152e37a5"), 1.2, true)
	for row in range(2):
		var slit := base + Vector2(0, -83.0 - row * 54.0)
		draw_rect(Rect2(slit - Vector2(4, 13), Vector2(8, 22)), Color("102633"))
		draw_line(slit - Vector2(4, 13), slit + Vector2(-4, 9), Color("527876"), 1.5, true)
	draw_circle(base + Vector2(0, -34), 17.0, Color("0e202a"), true)
	draw_rect(Rect2(base + Vector2(-17, -34), Vector2(34, 34)), Color("0e202a"))
	draw_line(base + Vector2(8, -19), base + Vector2(8, -16), GOLD, 2.0, true)
	var balcony := base + Vector2(-48, -205)
	draw_rect(Rect2(balcony, Vector2(96, 8)), Color("406565"))
	draw_line(balcony + Vector2(0, -9), balcony + Vector2(96, -9), Color("597978"), 2.0, true)
	for rail in range(7):
		var post := balcony + Vector2(rail * 16, -9)
		draw_line(post, post + Vector2(0, 9), Color("597978"), 1.0, true)
	draw_circle(lamp, 23.0, Color("0c222d"), true)
	_draw_lantern_glass(lamp, Vector2(24, 20), beacon_lit)
	draw_line(lamp + Vector2(-8, -19), lamp + Vector2(-8, 19), Color("4d5444"), 2.0, true)
	draw_line(lamp + Vector2(8, -19), lamp + Vector2(8, 19), Color("4d5444"), 2.0, true)
	var roof := PackedVector2Array([lamp + Vector2(-40, -19), lamp + Vector2(-29, -24),
		lamp + Vector2(0, -48), lamp + Vector2(29, -24), lamp + Vector2(40, -19)])
	draw_colored_polygon(roof, Color("173744"))
	draw_polyline(roof, Color("608680"), 2.0, true)
	draw_line(lamp + Vector2(0, -48), lamp + Vector2(0, -57), Color("7f9b8d"), 2.0, true)
	if beacon_lit:
		_glow(lamp, 80, PALE, 0.84)


func _draw_lantern_glass(point: Vector2, extents: Vector2, lit: bool) -> void:
	var glass := Rect2(point - extents, extents * 2.0)
	draw_rect(glass, Color("ffd98d") if lit else Color("2d4f54"))
	draw_rect(glass.grow(1), Color("537570"), false, 2.0)
	draw_rect(Rect2(point - extents * 0.45, extents * 0.9), Color("fff0bb") if lit else Color("42676a"))


func _glow(point: Vector2, diameter: float, color: Color, alpha: float) -> void:
	var size := Vector2.ONE * diameter
	draw_texture_rect(_halo, Rect2(point - size * 0.5, size), false, Color(color, alpha))


func _diamond(point: Vector2, size: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([point + Vector2(0, -size.y), point + Vector2(size.x, 0),
		point + Vector2(0, size.y), point + Vector2(-size.x, 0)]), color)
