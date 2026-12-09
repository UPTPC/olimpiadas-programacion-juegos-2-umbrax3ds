extends RefCounted
## Utilidades compartidas para crear texturas de degradado procedurales.


static func gradient(colors: Array[Color], offsets: Array[float],
		radial := false) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	ramp.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.width = 192 if radial else 8
	texture.height = 192
	if radial:
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
	else:
		texture.fill_to = Vector2(0.0, 1.0)
	return texture
