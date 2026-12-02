extends AnimatableBody2D
## Grúa que transporta a Nora siguiendo el recorrido definido en un marcador.

var width := 86.0
var travel := Vector2(0, -100)
var period := 3.1
var active := true

var _home: Vector2
var _time := 0.0


func _ready() -> void:
	_home = position
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	# Se mueve antes que Nora, para que move_and_slide reciba la velocidad actual del piso.
	process_physics_priority = -20
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 15)
	var solid := CollisionShape2D.new()
	solid.position.y = 7.5
	solid.shape = shape
	add_child(solid)


func reset_path() -> void:
	_time = 0.0
	position = _home
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if active:
		_time = fposmod(_time + delta, period)
		# El coseno frena en los extremos y evita un cambio brusco de sentido.
		position = _home + travel * (0.5 - 0.5 * cos(TAU * _time / period))


func _draw() -> void:
	var half := width * 0.5
	draw_rect(Rect2(-half, 0, width, 15), Color("263943"))
	draw_rect(Rect2(-half, 0, width, 3), Color("76ada3"))
	draw_rect(Rect2(-half + 3, 4, width - 6, 2), Color("172730"))
	for inset in [-half + 9, half - 9]:
		draw_circle(Vector2(inset, 10), 2.0, Color("c9a767"), true)
