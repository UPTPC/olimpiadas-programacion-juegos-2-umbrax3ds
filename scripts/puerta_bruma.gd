extends StaticBody2D
## Barrera del faro. El combate abre el paso con set_sealed(false).

var sealed := true
var _time := 0.0
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, 360)
	_shape.shape = rect
	_shape.position.y = -165.0
	add_child(_shape)


func _process(delta: float) -> void:
	_time += delta
	var screen_x := get_global_transform_with_canvas().origin.x
	if sealed and screen_x > -70.0 and screen_x < get_viewport_rect().size.x + 70.0:
		queue_redraw()


func set_sealed(value: bool) -> void:
	sealed = value
	# La colisión puede estar en uso si el Guardián cae durante un paso de física.
	_shape.set_deferred("disabled", not sealed)
	visible = sealed


func _draw() -> void:
	if not sealed:
		return
	var runes := Color("b68bbd")
	for side in [-1.0, 1.0]:
		var pillar := Vector2(22.0 * float(side), 0)
		draw_line(pillar, pillar + Vector2(0, -145), Color("273443"), 10, true)
		draw_line(pillar + Vector2(-3, 0), pillar + Vector2(-3, -145), Color("585070"), 2, true)
		draw_circle(pillar + Vector2(0, -145), 5, runes, true)
	draw_rect(Rect2(-18, -144, 36, 144), Color("826a9a56"))
	for index in range(5):
		var points := PackedVector2Array()
		var rise := fposmod(_time * 28.0 + index * 31.0, 144.0)
		for x in range(-17, 18, 3):
			points.append(Vector2(x, -rise + sin(float(x) * 0.17 + _time * 5.0 + index) * 3.0))
		draw_polyline(points, Color(runes, 0.59), 1.25, true)
