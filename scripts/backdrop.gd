extends Node2D

const VIEW_SIZE := Vector2(1152.0, 648.0)
const SKY_SPAN := 4300.0
const DECORATION_INTERVAL := 1.0 / 30.0


class FixedSprites extends Node2D:
	var texture: Texture2D
	var areas: Array[Rect2] = []
	var opacities := PackedFloat32Array()

	func append_at(center: Vector2, size: Vector2, opacity := 1.0) -> void:
		areas.append(Rect2(center - size * 0.5, size))
		opacities.append(opacity)

	func _draw() -> void:
		for index in range(areas.size()):
			draw_texture_rect(texture, areas[index], false, Color(1, 1, 1, opacities[index]))

var camera_x: float = VIEW_SIZE.x * 0.5

var _clock := 0.0
var _decoration_elapsed := DECORATION_INTERVAL
var _last_scroll := -1.0
var _moving_layers: Array[Node2D] = []
var _travel_factors := PackedFloat32Array()
var _mist: Array[Sprite2D] = []
var _mist_origins := PackedVector2Array()
var _stars: Array[Sprite2D] = []
var _star_opacity := PackedFloat32Array()


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 62217

	var sky := _gradient(
		[Color("#090f23"), Color("#14273d"), Color("#265260"), Color("#31616b")],
		[0.0, 0.36, 0.75, 1.0]
	)
	_sprite(self, sky, VIEW_SIZE * 0.5, VIEW_SIZE)
	var sky_glow := _gradient(
		[Color("#58788042"), Color("#58788019"), Color("#58788000")],
		[0.0, 0.58, 1.0],
		true
	)
	_sprite(self, sky_glow, Vector2(796, 310), Vector2(1430, 800))

	_build_stars(random)
	_build_moon()

	var distant := _layer(0.12)
	var distant_profile := _ridge(distant, random, 38.0, 345.0, 44.0, Color("#28495b"))
	_build_ridge_faces(distant, distant_profile, random, Color("#335465"))
	var low_haze := _gradient(
		[Color("#648b9224"), Color("#648b921c"), Color("#648b9200")],
		[0.0, 0.42, 1.0],
		true
	)
	_sprite(self, low_haze, Vector2(485, 405), Vector2(1430, 180))
	var middle := _layer(0.23)
	var middle_profile := _ridge(middle, random, 28.0, 420.0, 36.0, Color("#20414f"))
	_build_pines(middle, middle_profile, random, 86.0, 30.0, 74.0, Color("#214452"))

	var channel := _gradient(
		[Color("#3d657228"), Color("#355c694a"), Color("#19374568")],
		[0.0, 0.47, 1.0]
	)
	_sprite(self, channel, Vector2(VIEW_SIZE.x * 0.5, 564), Vector2(VIEW_SIZE.x, 168))
	var reflections := _layer(0.31)
	_build_reflections(reflections, random)

	var near := _layer(0.39)
	var near_profile := _ridge(near, random, 33.0, 600.0, 22.0, Color("#132e3b"))
	_build_pines(near, near_profile, random, 74.0, 48.0, 142.0, Color("#142f3c"))
	_build_mist()
	_process(0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	var scroll := maxf(camera_x - VIEW_SIZE.x * 0.5, 0.0)
	if scroll != _last_scroll:
		# Los planos más cercanos avanzan más. Se conserva la frecuencia de la cámara.
		_last_scroll = scroll
		for index in range(_moving_layers.size()):
			_moving_layers[index].position.x = -scroll * _travel_factors[index]

	# La niebla y el parpadeo cambian despacio y pueden compartir una cadencia menor.
	_decoration_elapsed += delta
	if _decoration_elapsed < DECORATION_INTERVAL:
		return
	_decoration_elapsed = fmod(_decoration_elapsed, DECORATION_INTERVAL)

	for index in range(_mist.size()):
		var time_offset := float(index)
		var ribbon := _mist[index]
		ribbon.position = _mist_origins[index] + Vector2(
			sin(_clock * (0.13 + time_offset * 0.025) + time_offset) * 37.0
				- scroll * (0.009 + time_offset * 0.006),
			sin(_clock * 0.32 + time_offset * 1.3) * 8.0
		)

	for index in range(_stars.size()):
		var phase := float(index) * 2.16
		_stars[index].modulate.a = _star_opacity[index] * (0.76 + sin(_clock * 0.68 + phase) * 0.24)


func _build_stars(random: RandomNumberGenerator) -> void:
	var field := _layer(0.024)
	var light := _gradient(
		[Color("#ddf1dc"), Color("#c5e1da7a"), Color("#c5e1da00")],
		[0.0, 0.25, 1.0],
		true
	)
	var fixed := _fixed_sprites(field, light)
	for index in range(72):
		var size := random.randf_range(2.8, 5.6)
		var position_in_sky := Vector2(
			random.randf_range(-25.0, 1385.0), random.randf_range(15.0, 318.0)
		)
		var opacity := random.randf_range(0.23, 0.8)
		if index % 6 == 0:
			var star := _sprite(field, light, position_in_sky, Vector2(size, size))
			_stars.append(star)
			_star_opacity.append(opacity)
		else:
			fixed.append_at(position_in_sky, Vector2(size, size), opacity)

	for anchor in [Vector2(72, 95), Vector2(571, 122), Vector2(1047, 87), Vector2(1263, 178)]:
		var ray := Color("#ccded395")
		_polygon(field, PackedVector2Array([
			anchor + Vector2(-6, 0), anchor + Vector2(-1, -1), anchor + Vector2(0, -7),
			anchor + Vector2(1, -1), anchor + Vector2(6, 0), anchor + Vector2(1, 1),
			anchor + Vector2(0, 7), anchor + Vector2(-1, 1)
		]), ray)


func _build_moon() -> void:
	var moon := _layer(0.075)
	var anchor := Vector2(825, 178)
	var halo := _gradient(
		[Color("#cde09f49"), Color("#92c0aa37"), Color("#a6c8bb0d"), Color("#a6c8bb00")],
		[0.0, 0.33, 0.72, 1.0],
		true
	)
	_sprite(moon, halo, anchor, Vector2(415, 415))
	_disc(moon, anchor, 76.0, Color("#e4edce37"))
	_disc(moon, anchor, 72.0, Color("#b2c6ad"))
	_disc(moon, anchor + Vector2(-7, -8), 62.0, Color("#c2d0af"))

	var moon_shades := [
		[Vector2(-18, -35), 19.0, Color("#aabfae60")],
		[Vector2(-26, -27), 10.0, Color("#aabfae52")],
		[Vector2(17, 18), 23.0, Color("#9fb8a863")],
		[Vector2(30, 10), 14.0, Color("#9fb8a853")],
		[Vector2(38, 32), 12.0, Color("#95aeaa55")],
		[Vector2(-46, 15), 9.0, Color("#9fb8a85d")],
		[Vector2(-36, 30), 6.0, Color("#9fb8a85a")],
		[Vector2(17, -41), 7.0, Color("#a9bfb156")],
		[Vector2(-4, 3), 6.0, Color("#a9bfb156")]
	]
	for crater in moon_shades:
		_disc(moon, anchor + crater[0], crater[1], crater[2])

	var veil := _gradient(
		[Color("#4e788858"), Color("#4e78882d"), Color("#4e788800")],
		[0.0, 0.53, 1.0],
		true
	)
	_sprite(moon, veil, anchor + Vector2(9, 36), Vector2(440, 51)).rotation = -0.09
	_sprite(moon, veil, anchor + Vector2(-38, 53), Vector2(490, 37)).rotation = -0.06


func _ridge(layer: Node2D, random: RandomNumberGenerator, step: float, height: float,
		relief: float, color: Color) -> PackedVector2Array:
	var profile := PackedVector2Array()
	var phase := random.randf_range(0.0, TAU)
	var x := -180.0
	while x <= SKY_SPAN:
		var swell := sin(x * 0.0082 + phase) * 0.59 + sin(x * 0.022 + phase) * 0.27
		var y := height + (swell + random.randf_range(-0.25, 0.25)) * relief
		profile.append(Vector2(x, y))
		x += step

	var outline := profile.duplicate()
	outline.append(Vector2(profile[-1].x, VIEW_SIZE.y + 10.0))
	outline.append(Vector2(profile[0].x, VIEW_SIZE.y + 10.0))
	_polygon(layer, outline, color)
	return profile


func _build_ridge_faces(layer: Node2D, profile: PackedVector2Array,
		random: RandomNumberGenerator, color: Color) -> void:
	for index in range(2, profile.size() - 2):
		var ridge := profile[index]
		if ridge.y >= minf(profile[index - 1].y, profile[index + 1].y):
			continue
		var below := Vector2(ridge.x - 36.0, ridge.y + random.randf_range(31.0, 58.0))
		_polygon(layer, PackedVector2Array([ridge, profile[index + 1], below]), color)


func _build_pines(layer: Node2D, profile: PackedVector2Array, random: RandomNumberGenerator,
		spacing: float, min_height: float, max_height: float, color: Color) -> void:
	var x := profile[0].x + 20.0
	var segment := 0
	while x < profile[-1].x - 10.0:
		while profile[segment + 1].x < x:
			segment += 1
		var mixed := inverse_lerp(profile[segment].x, profile[segment + 1].x, x)
		var y := lerpf(profile[segment].y, profile[segment + 1].y, mixed)
		if random.randf() > 0.22:
			var height := random.randf_range(min_height, max_height)
			var width := height * random.randf_range(0.14, 0.24)
			var shape := PackedVector2Array([
				Vector2(-0.1, 0.0), Vector2(-0.1, -0.21), Vector2(-1.0, -0.21),
				Vector2(-0.55, -0.48), Vector2(-0.79, -0.46), Vector2(-0.44, -0.69),
				Vector2(-0.56, -0.67), Vector2(-0.26, -0.85), Vector2(0.04, -1.0),
				Vector2(0.29, -0.84), Vector2(0.49, -0.65), Vector2(0.33, -0.68),
				Vector2(0.75, -0.47), Vector2(0.55, -0.49), Vector2(1.0, -0.21),
				Vector2(0.1, -0.21), Vector2(0.1, 0.0)
			])
			for index in range(shape.size()):
				shape[index] = Vector2(x, y + 2.0) + shape[index] * Vector2(width, height)
			_polygon(layer, shape, color.darkened(random.randf_range(0.0, 0.1)))
		x += random.randf_range(spacing * 0.29, spacing * 1.82)


func _build_reflections(layer: Node2D, random: RandomNumberGenerator) -> void:
	var glint := _gradient(
		[Color("#7ba6a459"), Color("#7ba6a42a"), Color("#7ba6a400")],
		[0.0, 0.43, 1.0],
		true
	)
	# Cada tramo guarda en un solo lienzo las ondulaciones que comparten textura.
	var patches: Dictionary[int, FixedSprites] = {}
	for index in range(64):
		var x := random.randf_range(-40.0, 3250.0)
		var y := random.randf_range(465.0, 591.0)
		var width := random.randf_range(18.0, 188.0)
		var height := random.randf_range(1.3, 2.8)
		var patch := floori(x / (VIEW_SIZE.x * 0.5))
		if not patches.has(patch):
			patches[patch] = _fixed_sprites(layer, glint)
		patches[patch].append_at(Vector2(x, y), Vector2(width, height))


func _fixed_sprites(parent: Node2D, texture: Texture2D) -> FixedSprites:
	var sprites := FixedSprites.new()
	sprites.texture = texture
	sprites.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(sprites)
	return sprites


func _build_mist() -> void:
	var fog := _gradient(
		[Color("#769e9c36"), Color("#5c8c922a"), Color("#5c8c9210"), Color("#5c8c9200")],
		[0.0, 0.42, 0.78, 1.0],
		true
	)
	_mist_origins = PackedVector2Array([Vector2(146, 477), Vector2(861, 512), Vector2(456, 573)])
	var sizes := [Vector2(980, 102), Vector2(1380, 156), Vector2(1390, 107)]
	for index in range(_mist_origins.size()):
		var ribbon := _sprite(self, fog, _mist_origins[index], sizes[index])
		ribbon.rotation = -0.025 + float(index) * 0.017
		_mist.append(ribbon)


func _layer(factor: float) -> Node2D:
	var layer := Node2D.new()
	add_child(layer)
	_moving_layers.append(layer)
	_travel_factors.append(factor)
	return layer


func _gradient(colors: Array[Color], offsets: Array[float], radial: bool = false) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	ramp.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.height = 192
	if radial:
		texture.width = 192
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
	else:
		texture.width = 8
		texture.fill_to = Vector2(0.0, 1.0)
	return texture


func _sprite(parent: Node2D, texture: Texture2D, origin: Vector2, size: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.position = origin
	sprite.scale = size / texture.get_size()
	parent.add_child(sprite)
	return sprite


func _disc(parent: Node2D, center: Vector2, radius: float, color: Color) -> void:
	var circle := PackedVector2Array()
	for index in range(64):
		circle.append(center + Vector2.from_angle(TAU * float(index) / 64.0) * radius)
	_polygon(parent, circle, color)


func _polygon(parent: Node2D, vertices: PackedVector2Array, color: Color) -> void:
	var polygon := Polygon2D.new()
	polygon.polygon = vertices
	polygon.color = color
	polygon.antialiased = true
	parent.add_child(polygon)
