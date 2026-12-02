extends Control

signal map_requested
signal level_requested(index: int)
signal title_requested

const LEVELS := ["El sendero", "Las ruinas", "El faro"]
const GOLD := Color("#e3b66f")
const DIM_GOLD := Color("#aa936d")
const BONE := Color("#e4ecdf")
const MUTED_INK := Color("#a2b9b5")
const SHORE := [
	Vector2(0, 42), Vector2(59, 61), Vector2(110, 59), Vector2(160, 72),
	Vector2(208, 84), Vector2(247, 104), Vector2(287, 100), Vector2(330, 116),
	Vector2(359, 110), Vector2(405, 84), Vector2(453, 74), Vector2(486, 84),
	Vector2(523, 81), Vector2(559, 105), Vector2(605, 117), Vector2(632, 146),
	Vector2(672, 155), Vector2(717, 138), Vector2(754, 145), Vector2(791, 120),
	Vector2(817, 118), Vector2(844, 101), Vector2(877, 109), Vector2(909, 136),
	Vector2(938, 147), Vector2(958, 174), Vector2(991, 174), Vector2(1044, 204),
]

@export_group("Colores del mapa")
@export var ocean_color := Color("#1a3545")
@export var land_color := Color("#284747")
@export var coast_color := Color("#5c796d")
@export var contour_color := Color("#85a39431")

@onready var _title: Control = $Inicio
@onready var _map: Control = $Mapa
@onready var _art: Control = %Terreno
@onready var _play: Button = %Jugar
@onready var _controls: Button = %Controles
@onready var _help: Control = %Ayuda
@onready var _enter: Button = %Entrar
@onready var _back: Button = %Volver
@onready var _progress: Label = %Progreso
@onready var _chosen: Label = %NivelElegido
@onready var _status: Label = %Estado
@onready var _markers: Array[Button] = [%Sendero, %Ruinas, %Faro]
@onready var _names: Array[Label] = [%NombreSendero, %NombreRuinas, %NombreFaro]

var _selected := 0
var _unlocked := 1
var _cleared := 0
var _land := PackedVector2Array()


func _ready() -> void:
	_play.pressed.connect(func() -> void: map_requested.emit())
	_controls.toggled.connect(func(open: bool) -> void: _help.visible = open)
	%Salir.pressed.connect(func() -> void: get_tree().quit())
	_back.pressed.connect(func() -> void: title_requested.emit())
	_enter.pressed.connect(_open_selected)
	for index in range(_markers.size()):
		_markers[index].pressed.connect(_choose_marker.bind(index))
		_markers[index].focus_entered.connect(_select_marker.bind(index))
	_land = PackedVector2Array(SHORE)
	_land.append(Vector2(1044, 417))
	_land.append(Vector2(0, 417))
	_art.draw.connect(_draw_map)


func show_title() -> void:
	show()
	_map.hide()
	_title.show()
	_controls.set_pressed_no_signal(false)
	_help.hide()
	_play.grab_focus()


func show_map(unlocked: int, cleared: int, selected: int) -> void:
	_unlocked = clampi(unlocked, 1, LEVELS.size())
	_cleared = clampi(cleared, 0, LEVELS.size())
	_selected = clampi(selected, 0, LEVELS.size() - 1)
	show()
	_title.hide()
	_map.show()
	_refresh_selection()
	_markers[_selected].grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		if _map.visible:
			get_viewport().set_input_as_handled()
			title_requested.emit()
		elif _help.visible:
			get_viewport().set_input_as_handled()
			_controls.button_pressed = false
		return
	if not _map.visible:
		return
	var step := 0
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		step = -1
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		step = 1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	_select_marker(clampi(_selected + step, 0, LEVELS.size() - 1))
	_markers[_selected].grab_focus()


func _select_marker(index: int) -> void:
	if _selected != index:
		_selected = index
		_refresh_selection()


func _choose_marker(index: int) -> void:
	_select_marker(index)
	_open_selected()


func _open_selected() -> void:
	if _selected < _unlocked:
		level_requested.emit(_selected)


func _refresh_selection() -> void:
	_progress.text = "%d de %d completados" % [_cleared, LEVELS.size()]
	_chosen.text = LEVELS[_selected]
	_enter.disabled = _selected >= _unlocked
	_enter.text = "Bloqueado" if _enter.disabled else "Entrar"
	if _enter.disabled:
		_status.text = "Completa el nivel anterior"
	elif _selected < _cleared:
		_status.text = "Completado"
	else:
		_status.text = "Disponible"

	for index in range(_markers.size()):
		var button := _markers[index]
		var unlocked := index < _unlocked
		var selected := index == _selected
		var fill := Color("#203642")
		var border := Color("#6d8890") if selected else Color("#3e5961")
		var ink := Color("#aac2c3") if selected else Color("#829ca0")
		if unlocked:
			fill = GOLD if selected else Color("#24383c")
			border = Color("#f3d3a0") if selected else DIM_GOLD
			ink = Color("#1a292e") if selected else BONE

		button.add_theme_stylebox_override("normal", _marker_style(fill, border))
		button.add_theme_stylebox_override("hover", _marker_style(fill.lightened(0.14), border.lightened(0.16)))
		button.add_theme_stylebox_override("pressed", _marker_style(fill.darkened(0.12), border))
		button.add_theme_stylebox_override("focus", _marker_focus(GOLD if unlocked else MUTED_INK))
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, ink)
		_names[index].add_theme_color_override("font_color", BONE if unlocked else MUTED_INK)
	_art.queue_redraw()


func _marker_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(28)
	return style


func _marker_focus(outline: Color) -> StyleBoxFlat:
	var style := _marker_style(Color.TRANSPARENT, outline)
	style.draw_center = false
	style.set_expand_margin_all(4.0)
	return style


func _draw_map() -> void:
	if _land.is_empty():
		return
	var bounds := Rect2(Vector2.ZERO, _art.size)
	_art.draw_rect(bounds, ocean_color)
	var shelf := PackedVector2Array()
	var foam := PackedVector2Array()
	for point: Vector2 in SHORE:
		shelf.append(point - Vector2(0, 17))
		foam.append(point - Vector2(0, 6))
	shelf.append(Vector2(bounds.size.x, bounds.size.y))
	shelf.append(Vector2(0, bounds.size.y))
	_art.draw_colored_polygon(shelf, ocean_color.lightened(0.09))
	_art.draw_polyline(foam, Color("#83a9a252"), 1.2, true)
	_art.draw_colored_polygon(_land, land_color)
	_art.draw_polyline(PackedVector2Array(SHORE), coast_color, 2.0, true)
	_draw_ink()
	_draw_forest(Vector2(126, 195), Vector2(100, 65), 22, 81)
	_draw_forest(Vector2(356, 178), Vector2(75, 43), 13, 26)
	_draw_forest(Vector2(597, 337), Vector2(162, 45), 32, 42)
	_draw_forest(Vector2(899, 307), Vector2(72, 51), 16, 72)
	_draw_ruins(Vector2(503, 198))
	_draw_lighthouse(Vector2(839, 120))
	_draw_trails()
	for index in range(_markers.size()):
		var corner := _marker_center(index) + Vector2(29, -24)
		if index >= _unlocked:
			_draw_lock(corner)
		elif index < _cleared:
			_draw_check(corner)
	_draw_compass(Vector2(974, 64))
	_art.draw_rect(bounds.grow(-0.5), Color("#5f7881"), false, 1.0)


func _draw_ink() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 206
	for index in range(440):
		var dot := Vector2(random.randf_range(3.0, 1041.0), random.randf_range(3.0, 414.0))
		var inland := Geometry2D.is_point_in_polygon(dot, _land)
		if inland:
			_art.draw_circle(dot, random.randf_range(0.5, 1.25), Color("#b2c3ab29"), true, -1.0, true)
		elif index % 3 == 0:
			_art.draw_line(dot, dot + Vector2(random.randf_range(4.0, 22.0), 0), Color("#83abb02c"), 1.0)
	_draw_contours(Vector2(120, 301), Vector2(157, 105), 0.25)
	_draw_contours(Vector2(405, 208), Vector2(155, 69), 1.8)
	_draw_contours(Vector2(747, 360), Vector2(226, 112), 0.75)
	_draw_contours(Vector2(989, 301), Vector2(151, 82), 3.4)


func _draw_contours(center: Vector2, footprint: Vector2, phase: float) -> void:
	for ring in range(4):
		var points := PackedVector2Array()
		for unit in range(73):
			var angle := TAU * float(unit) / 72.0
			var ripple := 1.0 + sin(angle * 3.0 + phase) * 0.14 + cos(angle * 5.0 - phase) * 0.07
			var point := center + Vector2.from_angle(angle) * footprint * (0.54 + float(ring) * 0.15) * ripple
			if Geometry2D.is_point_in_polygon(point, _land):
				points.append(point)
			else:
				if points.size() > 1:
					_art.draw_polyline(points, contour_color, 1.0, true)
				points = PackedVector2Array()
		if points.size() > 1:
			_art.draw_polyline(points, contour_color, 1.0, true)


func _draw_forest(center: Vector2, area: Vector2, count: int, seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var trees: Array[Vector2] = []
	for index in range(count):
		var offset := Vector2.from_angle(random.randf_range(0.0, TAU)) * sqrt(random.randf()) * area
		trees.append(center + offset)
	trees.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for tree in trees:
		var height := random.randf_range(14.0, 33.0)
		var width := height * 0.27
		_art.draw_line(tree + Vector2(0, -8), tree + Vector2(0, 3), Color("#172d35"), 2.0, true)
		var branches := PackedVector2Array([
			tree + Vector2(-width, -6), tree + Vector2(-width * 0.57, -height * 0.49),
			tree + Vector2(-width * 0.72, -height * 0.45), tree + Vector2(0, -height),
			tree + Vector2(width * 0.72, -height * 0.45), tree + Vector2(width * 0.54, -height * 0.49),
			tree + Vector2(width, -6),
		])
		_art.draw_colored_polygon(branches, Color("#213843"))
		_art.draw_polyline(branches, Color("#79938690"), 1.0, true)


func _draw_ruins(origin: Vector2) -> void:
	var rock := Color("#718680")
	var shadow := Color("#394e50")
	var floor_line := PackedVector2Array()
	for unit in range(33):
		var angle := TAU * float(unit) / 32.0
		floor_line.append(origin + Vector2.from_angle(angle) * Vector2(59, 11) + Vector2(2, 5))
	_art.draw_polyline(floor_line, Color("#a9b59458"), 1.2, true)
	_art.draw_rect(Rect2(origin + Vector2(-34, -44), Vector2(12, 46)), rock)
	_art.draw_rect(Rect2(origin + Vector2(22, -43), Vector2(12, 45)), rock)
	_art.draw_arc(origin + Vector2(0, -41), 28, PI, TAU, 30, rock, 10.0, true)
	_art.draw_rect(Rect2(origin + Vector2(-33, -20), Vector2(10, 3)), shadow)
	_art.draw_rect(Rect2(origin + Vector2(23, -10), Vector2(10, 3)), shadow)
	_art.draw_line(origin + Vector2(-7, -69), origin + Vector2(-10, -61), shadow, 2.0, true)
	_art.draw_rect(Rect2(origin + Vector2(-51, -16), Vector2(9, 16)), rock.darkened(0.13))
	_art.draw_rect(Rect2(origin + Vector2(43, -28), Vector2(9, 27)), rock.darkened(0.13))


func _draw_lighthouse(origin: Vector2) -> void:
	var beacon := origin - Vector2(0, 65)
	var stone := Color("#9aa495")
	_art.draw_colored_polygon(PackedVector2Array([
		beacon + Vector2(3, -2), beacon + Vector2(105, -37), beacon + Vector2(105, -12),
		beacon + Vector2(3, 3),
	]), Color("#e5b76e35"))
	_art.draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-16, 0), origin + Vector2(-10, -54),
		origin + Vector2(10, -54), origin + Vector2(16, 0),
	]), stone)
	_art.draw_line(origin + Vector2(-13, -28), origin + Vector2(13, -28), Color("#566c68"), 9.0, true)
	_art.draw_rect(Rect2(origin + Vector2(-14, -73), Vector2(28, 19)), Color("#344752"))
	_art.draw_rect(Rect2(origin + Vector2(-10, -70), Vector2(20, 13)), GOLD)
	_art.draw_line(beacon - Vector2(1, 6), beacon + Vector2(-1, 7), Color("#8a6448"), 2.0)
	_art.draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-18, -73), origin + Vector2(0, -87), origin + Vector2(18, -73),
	]), Color("#425965"))
	_art.draw_line(origin + Vector2(-21, 1), origin + Vector2(21, 1), Color("#384f54"), 3.0, true)


func _draw_trails() -> void:
	var points := [
		[
			_marker_center(0), Vector2(236, 279), Vector2(276, 291), Vector2(314, 282),
			Vector2(350, 251), Vector2(393, 247), Vector2(441, 264), Vector2(477, 252),
			_marker_center(1),
		],
		[
			_marker_center(1), Vector2(550, 247), Vector2(584, 230), Vector2(618, 205),
			Vector2(663, 213), Vector2(704, 195), Vector2(741, 197), Vector2(776, 168),
			_marker_center(2),
		],
	]
	for segment in range(points.size()):
		var curve := Curve2D.new()
		for index in range(points[segment].size()):
			var list: Array = points[segment]
			var first: Vector2 = list[maxi(index - 1, 0)]
			var last: Vector2 = list[mini(index + 1, list.size() - 1)]
			var tangent := (last - first) * 0.17
			curve.add_point(list[index], -tangent, tangent)
		_art.draw_polyline(curve.get_baked_points(), Color("#192b34"), 8.0, true)
		var ink := GOLD if segment < _cleared else Color("#7e9a8e")
		if segment + 1 >= _unlocked:
			ink = Color("#53766e")
		var length := curve.get_baked_length()
		var travel := 0.0
		while travel < length:
			_art.draw_line(curve.sample_baked(travel), curve.sample_baked(minf(travel + 7.0, length)), ink, 2.0, true)
			travel += 12.0


func _marker_center(index: int) -> Vector2:
	return _markers[index].position + _markers[index].size * 0.5


func _draw_lock(origin: Vector2) -> void:
	_art.draw_circle(origin, 11.0, Color("#1b303b"), true, -1.0, true)
	_art.draw_arc(origin + Vector2(0, -2), 3.5, PI, TAU, 10, MUTED_INK, 1.4, true)
	_art.draw_rect(Rect2(origin - Vector2(4.5, 2), Vector2(9, 7)), MUTED_INK)


func _draw_check(origin: Vector2) -> void:
	_art.draw_circle(origin, 11.0, Color("#284943"), true, -1.0, true)
	_art.draw_polyline(PackedVector2Array([origin + Vector2(-4, 0), origin + Vector2(-1, 3),
		origin + Vector2(5, -4)]), Color("#c2d7a3"), 2.0, true)


func _draw_compass(origin: Vector2) -> void:
	var ink := Color("#83a39e")
	_art.draw_arc(origin, 21.0, 0.0, TAU, 40, Color("#83a39e78"), 1.0, true)
	_art.draw_line(origin - Vector2(31, 0), origin + Vector2(31, 0), ink, 1.0, true)
	_art.draw_colored_polygon(PackedVector2Array([
		origin + Vector2(0, -28), origin + Vector2(6, 1), origin + Vector2(0, 22), origin + Vector2(-6, 1),
	]), Color("#506e74"))
	_art.draw_colored_polygon(PackedVector2Array([
		origin + Vector2(0, -28), origin + Vector2(6, 1), origin + Vector2(-6, 1),
	]), ink)
