extends Control

signal map_requested
signal level_requested(index: int)
signal title_requested

const LEVELS := ["El sendero", "Las ruinas", "La garganta", "Las grúas", "El arrecife", "El faro"]
const GOLD := Color("#e3b66f")
const DIM_GOLD := Color("#aa936d")
const BONE := Color("#e4ecdf")
const MUTED_INK := Color("#a2b9b5")
const SHORE := [
	Vector2(0, 42), Vector2(59, 61), Vector2(110, 59), Vector2(160, 72),
	Vector2(208, 84), Vector2(247, 104), Vector2(287, 100), Vector2(330, 123),
	Vector2(359, 110), Vector2(405, 84), Vector2(453, 74), Vector2(486, 84),
	Vector2(523, 91), Vector2(559, 111), Vector2(597, 112), Vector2(625, 149),
	Vector2(659, 182), Vector2(687, 205), Vector2(715, 233), Vector2(752, 251),
	Vector2(785, 242), Vector2(810, 210), Vector2(825, 188), Vector2(847, 146),
	Vector2(865, 109), Vector2(887, 92), Vector2(909, 91), Vector2(938, 102),
	Vector2(962, 126), Vector2(994, 134), Vector2(1044, 165),
]

@export_group("Colores del mapa")
@export var ocean_color := Color("#242c49")
@export var land_color := Color("#2a454c")
@export var coast_color := Color("#6a877e")
@export var contour_color := Color("#9bb7aa2f")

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
@onready var _markers: Array[Button] = [%Sendero, %Ruinas, %Garganta, %Gruas, %Arrecife, %Faro]
@onready var _names: Array[Label] = [
	%NombreSendero, %NombreRuinas, %NombreGarganta, %NombreGruas, %NombreArrecife, %NombreFaro
]

var _selected := 0
var _unlocked := 1
var _cleared := 0
var _land := PackedVector2Array()
var _progress_ready := false
var _route_art: Control
var _marker_themes: Array[Theme] = []
var _trails: Array[PackedVector2Array] = []
var _trail_dashes: Array[PackedVector2Array] = []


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
	# El papel queda debajo, la ruta y los sellos delante, y al final los botones.
	_route_art = Control.new()
	_route_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(_route_art)
	_art.move_child(_route_art, 0)
	_route_art.draw.connect(_draw_progress_art)
	_cache_trails()
	for unlocked in [false, true]:
		for selected in [false, true]:
			_marker_themes.append(_marker_theme(unlocked, selected))


func show_title() -> void:
	show()
	_map.hide()
	_title.show()
	_controls.set_pressed_no_signal(false)
	_help.hide()
	_play.grab_focus()


func show_map(unlocked: int, cleared: int, selected: int) -> void:
	var next_unlocked := clampi(unlocked, 1, LEVELS.size())
	var next_cleared := clampi(cleared, 0, LEVELS.size())
	var progress_changed := not _progress_ready or next_unlocked != _unlocked or next_cleared != _cleared
	var old_selected := _selected
	_unlocked = next_unlocked
	_cleared = next_cleared
	_selected = clampi(selected, 0, LEVELS.size() - 1)
	show()
	_title.hide()
	_map.show()
	if progress_changed:
		_refresh_progress()
	elif old_selected != _selected:
		_apply_marker_theme(old_selected)
		_apply_marker_theme(_selected)
	_refresh_footer()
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
		var previous := _selected
		_selected = index
		# Cambiar el foco solo actualiza los dos botones implicados.
		_apply_marker_theme(previous)
		_apply_marker_theme(_selected)
		_refresh_footer()


func _choose_marker(index: int) -> void:
	_select_marker(index)
	_open_selected()


func _open_selected() -> void:
	# Se puede consultar una parada cerrada sin entrar en ella.
	if _selected < _unlocked:
		level_requested.emit(_selected)


func _refresh_footer() -> void:
	_chosen.text = LEVELS[_selected]
	_enter.disabled = _selected >= _unlocked
	_enter.text = "Bloqueado" if _enter.disabled else "Entrar"
	if _enter.disabled:
		_status.text = "Completa el nivel anterior"
	elif _selected < _cleared:
		_status.text = "Completado"
	else:
		_status.text = "Disponible"


func _refresh_progress() -> void:
	_progress_ready = true
	_progress.text = "%d de %d completados" % [_cleared, LEVELS.size()]
	for index in range(_markers.size()):
		var unlocked := index < _unlocked
		var state_text := "Bloqueado"
		if unlocked:
			state_text = "Completado" if index < _cleared else "Disponible"
		_markers[index].tooltip_text = "%s · %s" % [LEVELS[index], state_text]
		_names[index].add_theme_color_override("font_color", BONE if unlocked else MUTED_INK)
		_apply_marker_theme(index)
	_route_art.queue_redraw()


func _apply_marker_theme(index: int) -> void:
	# Cuatro apariencias compartidas para la combinación de acceso y selección.
	var theme_index := (2 if index < _unlocked else 0) + (1 if index == _selected else 0)
	_markers[index].theme = _marker_themes[theme_index]


func _marker_theme(unlocked: bool, selected: bool) -> Theme:
	var fill := Color("#203642")
	var border := Color("#6d8890") if selected else Color("#3e5961")
	var ink := Color("#aac2c3") if selected else Color("#829ca0")
	if unlocked:
		fill = GOLD if selected else Color("#24383c")
		border = Color("#f3d3a0") if selected else DIM_GOLD
		ink = Color("#1a292e") if selected else BONE
	var appearance := Theme.new()
	appearance.set_stylebox(&"normal", &"Button", _marker_style(fill, border))
	appearance.set_stylebox(&"hover", &"Button", _marker_style(fill.lightened(0.14), border.lightened(0.16)))
	appearance.set_stylebox(&"pressed", &"Button", _marker_style(fill.darkened(0.12), border))
	appearance.set_stylebox(&"focus", &"Button", _marker_focus(GOLD if unlocked else MUTED_INK))
	for state in [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
		appearance.set_color(state, &"Button", ink)
	return appearance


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
	_draw_forest(Vector2(84, 200), Vector2(65, 52), 21, 81)
	_draw_forest(Vector2(321, 341), Vector2(80, 54), 18, 26)
	_draw_forest(Vector2(570, 353), Vector2(98, 43), 23, 42)
	_draw_forest(Vector2(912, 325), Vector2(126, 61), 23, 72)
	_draw_ruins(Vector2(266, 151))
	_draw_gorge(Vector2(418, 234))
	_draw_cranes(Vector2(572, 137))
	_draw_reef(Vector2(730, 209))
	_draw_lighthouse(Vector2(902, 104))
	_draw_compass(Vector2(974, 64))
	_art.draw_rect(bounds.grow(-0.5), Color("#5f7881"), false, 1.0)


func _draw_progress_art() -> void:
	_draw_trails()
	for index in range(_markers.size()):
		var corner := _marker_center(index) + Vector2(29, -24)
		if index >= _unlocked:
			_draw_lock(corner)
		elif index < _cleared:
			_draw_check(corner)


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
	_draw_contours(Vector2(106, 291), Vector2(147, 102), 0.25)
	_draw_contours(Vector2(406, 210), Vector2(155, 87), 1.8)
	_draw_contours(Vector2(681, 361), Vector2(218, 130), 0.75)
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


func _draw_gorge(origin: Vector2) -> void:
	var edge := PackedVector2Array([
		origin + Vector2(-49, -64), origin + Vector2(-24, -55), origin + Vector2(-24, -35),
		origin + Vector2(6, -30), origin + Vector2(-11, -16), origin + Vector2(23, -1),
		origin + Vector2(17, 14), origin + Vector2(51, 26), origin + Vector2(29, 6),
		origin + Vector2(38, -8), origin + Vector2(13, -24), origin + Vector2(22, -41),
		origin + Vector2(-8, -49), origin + Vector2(-7, -63), origin + Vector2(-32, -79),
	])
	_art.draw_colored_polygon(edge, Color("#1c3242"))
	_art.draw_polyline(edge, Color("#779197a0"), 1.5, true)
	_art.draw_polyline(PackedVector2Array([
		origin + Vector2(-27, -68), origin + Vector2(-15, -56), origin + Vector2(-17, -42),
		origin + Vector2(11, -36), origin + Vector2(3, -20), origin + Vector2(29, -7),
		origin + Vector2(24, 8), origin + Vector2(43, 22),
	]), Color("#4d7b8b"), 2.0, true)


func _draw_cranes(origin: Vector2) -> void:
	var metal := Color("#a19a88")
	_art.draw_line(origin + Vector2(-58, 7), origin + Vector2(57, 7), Color("#818e8d"), 4.0, true)
	_art.draw_line(origin + Vector2(-47, 12), origin + Vector2(48, 12), Color("#22343e"), 2.0, true)
	for spec in [Vector2(-35, 59), Vector2(22, 43)]:
		var base := origin + Vector2(spec.x, 7)
		var tip := base + Vector2(0, -spec.y)
		var end := tip + Vector2(43, 8)
		_art.draw_line(base, tip, metal, 3.0, true)
		_art.draw_line(tip, end, metal, 2.5, true)
		_art.draw_line(base - Vector2(0, spec.y * 0.53), tip + Vector2(22, 4), metal, 1.25, true)
		_art.draw_line(end, end + Vector2(0, 23), Color("#acb8ad"), 1.25, true)
		_art.draw_rect(Rect2(end + Vector2(-3, 23), Vector2(6, 5)), metal)
		_art.draw_line(base + Vector2(-7, -9), base + Vector2(7, -9), metal, 1.7, true)


func _draw_reef(origin: Vector2) -> void:
	for ring in range(3):
		var wake := PackedVector2Array()
		for index in range(31):
			var angle := -0.4 + float(index) * 0.156
			var bump := 1.0 + sin(angle * 4.0) * 0.14
			wake.append(origin + Vector2.from_angle(angle) * Vector2(43.0 + ring * 10.0, 18.0 + ring * 5.0) * bump)
		_art.draw_polyline(wake, Color("#78bcb46c"), 1.3, true)
	for rock in [Vector2(-27, 4), Vector2(-4, -9), Vector2(26, 3)]:
		var point: Vector2 = origin + rock
		_art.draw_colored_polygon(PackedVector2Array([
			point + Vector2(-13, 7), point + Vector2(-7, -5), point + Vector2(3, -9),
			point + Vector2(11, -3), point + Vector2(14, 6), point + Vector2(3, 11),
		]), Color("#4a797d"))
		_art.draw_line(point + Vector2(-6, -5), point + Vector2(3, -9), Color("#a5c2aa"), 1.4, true)


func _draw_lighthouse(origin: Vector2) -> void:
	var beacon := origin - Vector2(0, 65)
	var stone := Color("#9aa495")
	_art.draw_colored_polygon(PackedVector2Array([
		beacon - Vector2(3, 2), beacon - Vector2(101, 35), beacon - Vector2(101, 5),
		beacon + Vector2(-3, 3),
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


func _cache_trails() -> void:
	var points := [
		[
			_marker_center(0), Vector2(145, 275), Vector2(169, 244), Vector2(202, 229),
			Vector2(231, 209), _marker_center(1),
		],
		[
			_marker_center(1), Vector2(304, 205), Vector2(330, 226), Vector2(349, 259),
			Vector2(385, 272), _marker_center(2),
		],
		[
			_marker_center(2), Vector2(463, 272), Vector2(486, 249), Vector2(508, 216),
			Vector2(530, 201), _marker_center(3),
		],
		[
			_marker_center(3), Vector2(609, 170), Vector2(640, 179), Vector2(656, 204),
			Vector2(689, 215), Vector2(711, 233), _marker_center(4),
		],
		[
			_marker_center(4), Vector2(770, 222), Vector2(794, 194), Vector2(818, 176),
			Vector2(845, 145), Vector2(865, 132), _marker_center(5),
		],
	]
	for list: Array in points:
		var curve := Curve2D.new()
		for index in range(list.size()):
			var first: Vector2 = list[maxi(index - 1, 0)]
			var last: Vector2 = list[mini(index + 1, list.size() - 1)]
			# Las tangentes suavizan las esquinas sin cambiar las paradas dibujadas.
			var tangent := (last - first) * 0.17
			curve.add_point(list[index], -tangent, tangent)
		_trails.append(curve.get_baked_points())
		var dashes := PackedVector2Array()
		var length := curve.get_baked_length()
		var travel := 0.0
		while travel < length:
			dashes.append(curve.sample_baked(travel))
			dashes.append(curve.sample_baked(minf(travel + 7.0, length)))
			travel += 12.0
		_trail_dashes.append(dashes)


func _draw_trails() -> void:
	for segment in range(_trails.size()):
		_route_art.draw_polyline(_trails[segment], Color("#192b34"), 8.0, true)
		var ink := GOLD if segment < _cleared else Color("#7e9a8e")
		if segment + 1 >= _unlocked:
			ink = Color("#53766e")
		_route_art.draw_multiline(_trail_dashes[segment], ink, 2.0, true)


func _marker_center(index: int) -> Vector2:
	return _markers[index].position + _markers[index].size * 0.5


func _draw_lock(origin: Vector2) -> void:
	_route_art.draw_circle(origin, 11.0, Color("#1b303b"), true, -1.0, true)
	_route_art.draw_arc(origin + Vector2(0, -2), 3.5, PI, TAU, 10, MUTED_INK, 1.4, true)
	_route_art.draw_rect(Rect2(origin - Vector2(4.5, 2), Vector2(9, 7)), MUTED_INK)


func _draw_check(origin: Vector2) -> void:
	_route_art.draw_circle(origin, 11.0, Color("#284943"), true, -1.0, true)
	_route_art.draw_polyline(PackedVector2Array([origin + Vector2(-4, 0), origin + Vector2(-1, 3),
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
