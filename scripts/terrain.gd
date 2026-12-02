extends Node2D

const CELL := 48
const EARTH := Color("102831")
const EDGE := Color("356265")
const GRASS := Color("437e75")

var patches: Array[Rect2]
var spikes: Array[Rect2]


func build(ground_rects: Array[Rect2], spike_rects: Array[Rect2]) -> void:
	patches = ground_rects
	spikes = spike_rects
	var ground := StaticBody2D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.name = "Colisiones"
	add_child(ground)
	for patch in patches:
		var box := RectangleShape2D.new()
		box.size = patch.size
		var collision := CollisionShape2D.new()
		collision.shape = box
		collision.position = patch.get_center()
		ground.add_child(collision)
	queue_redraw()


func _draw() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 872
	for patch in patches:
		for x in range(0, ceili(patch.size.x), CELL):
			var width := minf(CELL, patch.size.x - x)
			for y in range(0, ceili(patch.size.y), CELL):
				var height := minf(CELL, patch.size.y - y)
				_draw_stone(Rect2(patch.position + Vector2(x, y), Vector2(width, height)), random)
			_draw_grass(patch.position + Vector2(x, 0), width, patch.size.y, random)
	for patch in spikes:
		_draw_spikes(patch)


func _draw_stone(cell: Rect2, random: RandomNumberGenerator) -> void:
	var point := cell.position
	var tile_color := EARTH.lightened(random.randf_range(0.0, 0.039))
	draw_rect(cell, tile_color)
	if cell.size.x < 47.0 or cell.size.y < 46.0:
		return
	var x := random.randf_range(7.0, 34.0)
	var y := random.randf_range(14.0, 39.0)
	var seam := tile_color.lightened(0.045)
	draw_polyline(PackedVector2Array([point + Vector2(3, y), point + Vector2(x - 4, y),
		point + Vector2(x, y - 3), point + Vector2(46, y - 3)]), seam, 1.0)
	draw_line(point + Vector2(x, y - 3), point + Vector2(x + 2, y - 12), seam, 1.0)
	for mark in range(3):
		var pebble := point + Vector2(random.randf_range(5.0, 44.0), random.randf_range(10.0, 44.0))
		draw_circle(pebble, random.randf_range(0.6, 1.65), Color("45707160"))
	if random.randf() < 0.22:
		var vein := point + Vector2(random.randf_range(8.0, 34.0), random.randf_range(19.0, 39.0))
		draw_line(vein, vein + Vector2(8, -4), Color("4a878060"), 1.0, true)


func _draw_grass(point: Vector2, width: float, depth: float, random: RandomNumberGenerator) -> void:
	draw_rect(Rect2(point, Vector2(width, minf(9, depth))), Color("21464b"))
	draw_rect(Rect2(point, Vector2(width, minf(2, depth))), EDGE)
	for tuft in range(mini(5, int(width / 9.0))):
		var x := tuft * 9.0 + random.randf_range(2.0, 7.0)
		var height := random.randf_range(2.0, 8.0)
		var rise := Vector2(x, 1.0)
		draw_colored_polygon(PackedVector2Array([point + rise + Vector2(-2, 1),
			point + rise + Vector2(random.randf_range(-4, 4), -height), point + rise + Vector2(3, 1)]), GRASS)
	if width > 42.0 and random.randf() < 0.22:
		var stem := point + Vector2(random.randf_range(10, 35), 0)
		draw_line(stem, stem + Vector2(3, -13), Color("508b7b"), 1.2, true)
		draw_line(stem + Vector2(2, -6), stem + Vector2(8, -9), Color("508b7b"), 1.2, true)
		draw_circle(stem + Vector2(3, -13), 2.1, Color("9abe9c"))


func _draw_spikes(patch: Rect2) -> void:
	var count := maxi(1, roundi(patch.size.x / 16.0))
	var width := patch.size.x / count
	var base := Vector2(patch.position.x, patch.end.y)
	for index in range(count):
		var foot := base + Vector2(index * width + 1, 1)
		var height := minf(patch.size.y, 22 - (index % 2) * 5)
		var tip := foot + Vector2(width * 0.47, -height)
		var heel := foot + Vector2(width - 1.0, 0)
		draw_colored_polygon(PackedVector2Array([foot, tip, heel]), Color("925641"))
		draw_colored_polygon(PackedVector2Array([foot, tip, foot + Vector2(width * 0.6, 0)]), Color("d18c69"))
		draw_line(foot, tip, Color("f4bf8d"), 1.2, true)
