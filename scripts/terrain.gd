extends Node2D

const CELL := 48
const EARTH := Color("102831")
const EDGE := Color("356265")
const GRASS := Color("437e75")

var patches: Array[Rect2i]
var spikes: Array[Rect2i]


func _ready() -> void:
	var ground := StaticBody2D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.name = "Colisiones"
	add_child(ground)
	for patch in patches:
		var box := RectangleShape2D.new()
		box.size = Vector2(patch.size * CELL)
		var collision := CollisionShape2D.new()
		collision.shape = box
		collision.position = Vector2(patch.position * CELL) + box.size * 0.5
		ground.add_child(collision)


func _draw() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 872
	var occupied := {}
	for patch in patches:
		for y in range(patch.position.y, patch.end.y):
			for x in range(patch.position.x, patch.end.x):
				occupied[Vector2i(x, y)] = true
	for cell: Vector2i in occupied:
		_draw_stone(cell, random)
	for cell: Vector2i in occupied:
		if not occupied.has(cell + Vector2i.UP):
			_draw_grass(cell, random)
	for patch in spikes:
		for x in range(patch.position.x, patch.end.x):
			_draw_spikes(Vector2(x * CELL, (patch.position.y + 1) * CELL))


func _draw_stone(cell: Vector2i, random: RandomNumberGenerator) -> void:
	var point := Vector2(cell * CELL)
	var tile_color := EARTH.lightened(random.randf_range(0.0, 0.039))
	draw_rect(Rect2(point, Vector2(CELL + 0.5, CELL + 0.5)), tile_color)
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


func _draw_grass(cell: Vector2i, random: RandomNumberGenerator) -> void:
	var point := Vector2(cell * CELL)
	draw_rect(Rect2(point, Vector2(CELL + 0.25, 9)), Color("21464b"))
	draw_rect(Rect2(point, Vector2(CELL + 0.25, 2)), EDGE)
	for tuft in range(5):
		var x := tuft * 9.0 + random.randf_range(2.0, 7.0)
		var height := random.randf_range(2.0, 8.0)
		var rise := Vector2(x, 1.0)
		draw_colored_polygon(PackedVector2Array([point + rise + Vector2(-2, 1),
			point + rise + Vector2(random.randf_range(-4, 4), -height), point + rise + Vector2(3, 1)]), GRASS)
	if random.randf() < 0.22:
		var stem := point + Vector2(random.randf_range(10, 35), 0)
		draw_line(stem, stem + Vector2(3, -13), Color("508b7b"), 1.2, true)
		draw_line(stem + Vector2(2, -6), stem + Vector2(8, -9), Color("508b7b"), 1.2, true)
		draw_circle(stem + Vector2(3, -13), 2.1, Color("9abe9c"))


func _draw_spikes(base: Vector2) -> void:
	for index in range(3):
		var foot := base + Vector2(2 + index * 15, 1)
		var tip := foot + Vector2(7, -22 + (index % 2) * 5)
		var heel := foot + Vector2(15, 0)
		draw_colored_polygon(PackedVector2Array([foot, tip, heel]), Color("925641"))
		draw_colored_polygon(PackedVector2Array([foot, tip, foot + Vector2(9, 0)]), Color("d18c69"))
		draw_line(foot, tip, Color("f4bf8d"), 1.2, true)
