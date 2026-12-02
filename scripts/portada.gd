extends Control

const VIEW := Vector2(1152, 648)
const MOON := Vector2(815, 173)
const BEACON := Vector2(900, 219)
const LANTERN := Vector2(696, 501)
const MOTION_INTERVAL := 1.0 / 30.0

var _sky: GradientTexture2D
var _water: GradientTexture2D
var _indigo: GradientTexture2D
var _lavender: GradientTexture2D
var _amber: GradientTexture2D
var _haze: GradientTexture2D
var _effects: Node2D
var _beam: Node2D
var _tower_glow: Sprite2D
var _lantern_glow: Sprite2D
var _sea_mist: Sprite2D
var _shore_mist: Sprite2D
var _embers: Array[Sprite2D] = []
var _time := 0.0
var _frame_wait := 0.0


func _ready() -> void:
	_sky = _gradient(
		[Color("#080b1d"), Color("#161b37"), Color("#313656"), Color("#524459")],
		[0.0, 0.42, 0.76, 1.0]
	)
	_water = _gradient(
		[Color("#4e475e"), Color("#2d354d"), Color("#101b33")],
		[0.0, 0.26, 1.0]
	)
	_indigo = _gradient(
		[Color("#8269b181"), Color("#64549568"), Color("#4145792c"), Color("#41457900")],
		[0.0, 0.34, 0.73, 1.0], true
	)
	_lavender = _gradient(
		[Color("#bbc2e07d"), Color("#969ac456"), Color("#9495c300")],
		[0.0, 0.32, 1.0], true
	)
	_amber = _gradient(
		[Color("#ffc985b4"), Color("#ffd39265"), Color("#d8914a19"), Color("#d8914a00")],
		[0.0, 0.26, 0.60, 1.0], true
	)
	_haze = _gradient(
		[Color("#b6b1c45c"), Color("#a6a4bf3e"), Color("#6b83a827"), Color("#6b83a800")],
		[0.0, 0.30, 0.73, 1.0], true
	)
	_build_motion()
	_update_motion()
	visibility_changed.connect(_sync_motion_visibility)
	_sync_motion_visibility()
	queue_redraw()


func _sync_motion_visibility() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_time += delta
	_frame_wait += delta
	if _frame_wait >= MOTION_INTERVAL:
		_frame_wait = fmod(_frame_wait, MOTION_INTERVAL)
		_update_motion()


func _draw() -> void:
	if _sky == null:
		return
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, VIEW), false)
	_cloud(_indigo, Vector2(793, 204), Vector2(978, 355), -0.29)
	_cloud(_indigo, Vector2(985, 86), Vector2(652, 299), -0.36)
	_cloud(_lavender, Vector2(982, 204), Vector2(550, 117), -0.39, Color(0.83, 0.86, 1.0, 0.52))
	_cloud(_lavender, Vector2(634, 288), Vector2(572, 112), -0.36, Color(0.77, 0.69, 0.97, 0.39))
	_draw_stars()
	_draw_moon()
	draw_texture_rect(_water, Rect2(0, 377, VIEW.x, VIEW.y - 377), false)
	_draw_ridges()
	_draw_water()
	_draw_rocks()
	_draw_tower()
	_draw_keeper()


func _draw_stars() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 904
	for index in range(165):
		var x := random.randf_range(12.0, 1142.0)
		var y := random.randf_range(10.0, 360.0)
		var radius := random.randf_range(0.48, 1.62)
		var light := random.randf_range(0.14, 0.57)
		draw_circle(Vector2(x, y), radius, Color(0.76, 0.78, 0.9, light), true, -1.0, true)
	for point in [Vector2(540, 72), Vector2(1027, 106), Vector2(650, 163),
			Vector2(1076, 252), Vector2(984, 179), Vector2(708, 61), Vector2(964, 288)]:
		draw_line(point - Vector2(0, 5), point + Vector2(0, 5), Color("#e9dabf92"), 1.2, true)
		draw_line(point - Vector2(4, 0), point + Vector2(4, 0), Color("#e9dabf7f"), 1.0, true)
		draw_circle(point, 1.4, Color("#efdeca"), true, -1.0, true)


func _draw_moon() -> void:
	_cloud(_lavender, MOON, Vector2(345, 345), 0.0)
	draw_circle(MOON, 91.0, Color("#c9c7d76b"), true, -1.0, true)
	draw_circle(MOON, 87.0, Color("#d8d3c9"), true, -1.0, true)
	draw_circle(MOON + Vector2(0, 7), 79.0, Color("#c4c7c9"), true, -1.0, true)
	for crater in [Vector3(-31, -31, 23), Vector3(-43, -22, 14), Vector3(29, 20, 27),
			Vector3(44, 9, 16), Vector3(-43, 23, 14), Vector3(9, -39, 12), Vector3(11, 5, 9)]:
		draw_circle(MOON + Vector2(crater.x, crater.y), crater.z, Color("#8f9aa853"), true, -1.0, true)
	_cloud(_haze, MOON + Vector2(-30, 25), Vector2(485, 72), -0.12, Color(0.70, 0.74, 0.93, 0.70))
	_cloud(_indigo, MOON + Vector2(73, 67), Vector2(442, 105), -0.10, Color(0.77, 0.80, 1.0, 0.67))


func _draw_ridges() -> void:
	_shape([
		Vector2(0, 363), Vector2(77, 343), Vector2(148, 355), Vector2(213, 331),
		Vector2(289, 344), Vector2(400, 356), Vector2(471, 334), Vector2(534, 353),
		Vector2(609, 373), Vector2(662, 370), Vector2(732, 388), Vector2(820, 382),
		Vector2(951, 365), Vector2(999, 376), Vector2(1087, 349), Vector2(1152, 369),
		Vector2(1152, 417), Vector2(0, 417),
	], Color("#424561"))
	_shape([
		Vector2(0, 365), Vector2(98, 382), Vector2(171, 368), Vector2(227, 385),
		Vector2(331, 366), Vector2(448, 380), Vector2(505, 396), Vector2(592, 386),
		Vector2(650, 407), Vector2(721, 419), Vector2(805, 406), Vector2(878, 414),
		Vector2(974, 401), Vector2(1036, 383), Vector2(1152, 399),
		Vector2(1152, 421), Vector2(0, 426),
	], Color("#26364e"))
	_cloud(_haze, Vector2(633, 412), Vector2(920, 100), -0.03, Color(0.89, 0.91, 1.0, 0.54))


func _draw_water() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 2483
	for index in range(175):
		var y := random.randf_range(420.0, 646.0)
		var x := random.randf_range(359.0, 1190.0)
		var stretch := random.randf_range(15.0, 92.0) * lerpf(0.42, 1.22, (y - 420.0) / 226.0)
		var color := Color(0.56, 0.57, 0.69, random.randf_range(0.035, 0.24))
		draw_line(Vector2(x, y), Vector2(x + stretch, y), color, 1.0, true)
	_cloud(_amber, Vector2(904, 536), Vector2(195, 159), 0.09, Color(0.77, 0.52, 0.43, 0.30))


func _draw_rocks() -> void:
	_shape([
		Vector2(766, 564), Vector2(782, 521), Vector2(816, 510), Vector2(824, 477),
		Vector2(849, 470), Vector2(869, 439), Vector2(924, 438), Vector2(946, 456),
		Vector2(965, 456), Vector2(987, 490), Vector2(1018, 493), Vector2(1024, 526),
		Vector2(1070, 548), Vector2(1062, 572), Vector2(1022, 583), Vector2(941, 580),
		Vector2(912, 591), Vector2(838, 579), Vector2(803, 584),
	], Color("#18273e"))
	_shape([
		Vector2(816, 510), Vector2(824, 477), Vector2(849, 470), Vector2(869, 439),
		Vector2(924, 438), Vector2(946, 456), Vector2(913, 466), Vector2(873, 465),
		Vector2(840, 494),
	], Color("#415164"))
	_shape([
		Vector2(849, 479), Vector2(884, 465), Vector2(901, 473), Vector2(883, 512),
		Vector2(848, 535), Vector2(836, 570), Vector2(810, 577), Vector2(822, 538),
	], Color("#263a50"))
	_shape([
		Vector2(926, 470), Vector2(947, 457), Vector2(966, 460), Vector2(990, 491),
		Vector2(1018, 493), Vector2(1023, 520), Vector2(965, 511), Vector2(957, 492),
	], Color("#33445b"))
	_shape([
		Vector2(0, 559), Vector2(159, 554), Vector2(211, 533), Vector2(268, 553),
		Vector2(369, 531), Vector2(481, 554), Vector2(514, 540), Vector2(562, 535),
		Vector2(620, 521), Vector2(655, 522), Vector2(686, 528), Vector2(722, 538),
		Vector2(708, 561), Vector2(738, 583), Vector2(698, 602), Vector2(687, 629),
		Vector2(715, 648), Vector2(0, 648),
	], Color("#121d32"))
	_line([
		Vector2(402, 539), Vector2(483, 551), Vector2(513, 538), Vector2(561, 534),
		Vector2(618, 520), Vector2(654, 521), Vector2(686, 527), Vector2(721, 538),
	], Color("#455b6d"), 2.2)
	_line([
		Vector2(424, 582), Vector2(471, 578), Vector2(525, 568), Vector2(561, 569),
		Vector2(610, 545), Vector2(650, 540), Vector2(689, 549),
	], Color("#34475c"), 1.5)
	var grass := RandomNumberGenerator.new()
	grass.seed = 550
	for index in range(34):
		var x := grass.randf_range(509.0, 707.0)
		var y := lerpf(535.0, 524.0, (x - 509.0) / 198.0) + grass.randf_range(-1.0, 6.0)
		var foot := Vector2(x, y)
		draw_line(foot, foot + Vector2(grass.randf_range(-5.0, 4.0), grass.randf_range(-7.0, -1.0)),
			Color("#53636b84"), 1.15, true)


func _draw_tower() -> void:
	var stone := Color("#73808b")
	var trim := Color("#939ba0")
	var body: Array[Vector2] = [
		Vector2(850, 451), Vector2(867, 245), Vector2(931, 245), Vector2(956, 451),
	]
	_shape(body, stone)
	_shape([
		Vector2(851, 444), Vector2(867, 248), Vector2(879, 245), Vector2(869, 450),
	], Color("#a0a29c"))
	_shape([
		Vector2(911, 249), Vector2(931, 245), Vector2(956, 451), Vector2(919, 451),
	], Color("#45576b"))
	for stripe in [Vector3(863, 269, 934), Vector3(859, 312, 940), Vector3(855, 358, 946),
			Vector3(851, 408, 952), Vector3(850, 444, 955)]:
		draw_line(Vector2(stripe.x, stripe.y), Vector2(stripe.z, stripe.y), Color("#49596d"), 2.2, true)
	draw_rect(Rect2(888, 298, 13, 26), Color("#26354e"))
	draw_rect(Rect2(891, 302, 7, 13), Color("#e3bd82"))
	draw_rect(Rect2(901, 354, 12, 23), Color("#26354e"))
	_shape([
		Vector2(879, 450), Vector2(879, 423), Vector2(884, 407), Vector2(896, 403),
		Vector2(906, 409), Vector2(913, 424), Vector2(913, 450),
	], Color("#243249"))
	draw_rect(Rect2(901, 431, 3, 4), Color("#bca579"))
	draw_rect(Rect2(851, 239, 99, 10), Color("#45586d"))
	draw_line(Vector2(852, 232), Vector2(948, 232), trim, 2.0, true)
	for x in range(852, 951, 12):
		draw_line(Vector2(x, 232), Vector2(x, 243), trim, 1.5, true)
	draw_rect(Rect2(869, 196, 60, 41), Color("#524944"))
	draw_rect(Rect2(875, 201, 48, 30), Color("#eda958"))
	draw_rect(Rect2(881, 204, 36, 24), Color("#ffe9a3"))
	draw_line(Vector2(898, 198), Vector2(898, 233), Color("#d09463"), 2.0, true)
	_shape([
		Vector2(860, 197), Vector2(898, 164), Vector2(937, 197),
	], Color("#536476"))
	_line([Vector2(858, 197), Vector2(898, 163), Vector2(939, 197)], trim, 2.0)
	draw_line(Vector2(898, 154), Vector2(898, 166), Color("#8d99a2"), 2.0, true)
	_cloud(_amber, BEACON, Vector2(181, 147), 0.0, Color(1, 0.93, 0.80, 0.60))


func _draw_keeper() -> void:
	var figure := Vector2(660, 527)
	_shape([
		figure + Vector2(-12, -33), figure + Vector2(9, -33), figure + Vector2(17, -10),
		figure + Vector2(5, -5), figure + Vector2(-15, -8), figure + Vector2(-21, -12),
	], Color("#b77843"))
	_shape([
		figure + Vector2(-12, -34), figure + Vector2(-13, -47), figure + Vector2(-5, -54),
		figure + Vector2(9, -51), figure + Vector2(16, -41), figure + Vector2(12, -33),
	], Color("#d29a58"))
	_shape([
		figure + Vector2(7, -47), figure + Vector2(15, -41), figure + Vector2(13, -34),
		figure + Vector2(7, -35), figure + Vector2(4, -42),
	], Color("#31283b"))
	_line([figure + Vector2(-5, -10), figure + Vector2(-9, 1), figure + Vector2(-13, 1)],
		Color("#2f2e42"), 4.0)
	_line([figure + Vector2(7, -8), figure + Vector2(9, 0), figure + Vector2(16, 0)],
		Color("#2f2e42"), 4.0)
	_line([figure + Vector2(6, -24), figure + Vector2(21, -20), figure + Vector2(31, -25)],
		Color("#b47542"), 6.0)
	draw_arc(LANTERN - Vector2(0, 5), 4.0, PI, TAU, 12, Color("#a28964"), 1.3, true)
	draw_rect(Rect2(LANTERN - Vector2(7, 6), Vector2(14, 15)), Color("#322935"))
	draw_rect(Rect2(LANTERN - Vector2(4, 4), Vector2(8, 10)), Color("#ffd38b"))


func _build_motion() -> void:
	_effects = Node2D.new()
	add_child(_effects)
	_beam = Node2D.new()
	_beam.position = BEACON + Vector2(19, 0)
	_effects.add_child(_beam)
	# La luz gira alrededor de la linterna. Sus vértices y degradados se crean una vez.
	for layer in range(3):
		var spread := 31.0 - layer * 9.0
		var reach := 326.0 - layer * 22.0
		var intensity := 0.08 + layer * 0.042
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([
			Vector2(0, -7), Vector2(reach, -spread), Vector2(reach, spread), Vector2(0, 7),
		])
		ray.vertex_colors = PackedColorArray([
			Color(1.0, 0.79, 0.54, intensity), Color(1.0, 0.83, 0.62, 0.0),
			Color(1.0, 0.83, 0.62, 0.0), Color(1.0, 0.79, 0.54, intensity),
		])
		_beam.add_child(ray)
	_tower_glow = _motion_sprite(_amber, Vector2(134, 125))
	_tower_glow.position = BEACON
	_lantern_glow = _motion_sprite(_amber, Vector2(112, 98))
	_lantern_glow.position = LANTERN
	_sea_mist = _motion_sprite(_haze, Vector2(812, 77), Color(0.86, 0.91, 1.0, 0.45))
	_shore_mist = _motion_sprite(_haze, Vector2(1056, 106), Color(0.82, 0.86, 1.0, 0.36))
	var ember := _gradient(
		[Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)], [0.0, 0.54, 1.0], true
	)
	for index in range(12):
		_embers.append(_motion_sprite(ember, Vector2(3.0, 3.0), Color(1.0, 0.78, 0.51)))


func _update_motion() -> void:
	# El seno suaviza ambos extremos del barrido y las variaciones de la llama.
	_beam.rotation = sin(_time * 0.47 + 0.30) * 0.16 - 0.07
	var pulse := 0.65 + sin(_time * 2.2) * 0.09 + sin(_time * 5.9) * 0.04
	_tower_glow.modulate = Color(1.0, 0.87, 0.68, pulse)
	_lantern_glow.modulate = Color(1.0, 0.81, 0.48, pulse * 0.84)
	_sea_mist.position = Vector2(880 + sin(_time * 0.28) * 66.0, 466)
	_shore_mist.position = Vector2(679 - cos(_time * 0.26) * 71.0, 553)
	for index in range(_embers.size()):
		var drift := sin(_time * 0.61 + index * 1.5) * 12.0
		_embers[index].position = Vector2(598.0 + index * 46.0 + drift, 396.0 + (index * 79 % 180) + drift * 0.4)
		_embers[index].modulate.a = 0.18 + sin(_time * 0.94 + index * 2.3) * 0.16


func _motion_sprite(texture: Texture2D, extent: Vector2, tint := Color.WHITE) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = extent / texture.get_size()
	sprite.modulate = tint
	_effects.add_child(sprite)
	return sprite


func _cloud(texture: Texture2D, center: Vector2, extent: Vector2, rotation: float, tint := Color.WHITE) -> void:
	draw_set_transform(center, rotation)
	draw_texture_rect(texture, Rect2(-extent * 0.5, extent), false, tint)
	draw_set_transform(Vector2.ZERO)


func _shape(vertices: Array[Vector2], tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(vertices), tint)


func _line(vertices: Array[Vector2], tint: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(vertices), tint, width, true)


func _gradient(colors: Array[Color], offsets: Array[float], radial := false) -> GradientTexture2D:
	var stops := Gradient.new()
	stops.colors = PackedColorArray(colors)
	stops.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = stops
	texture.width = 192 if radial else 8
	texture.height = 192
	if radial:
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
	else:
		texture.fill_to = Vector2(0.0, 1.0)
	return texture
