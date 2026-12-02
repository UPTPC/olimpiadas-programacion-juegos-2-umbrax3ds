extends Control
## Presenta las páginas del prólogo o el epílogo y avisa al terminar.

signal finished

var _pages: Array = []
var _index := 0
var _elapsed := 0.0

@onready var _chapter: Label = $Marco/Capitulo
@onready var _body: Label = $Marco/Texto
@onready var _next: Button = $Marco/Siguiente
@onready var _skip: Button = $Marco/Saltar


func _ready() -> void:
	_next.pressed.connect(_advance)
	_skip.pressed.connect(_finish)
	hide()


func show_pages(pages: Array, voice: String) -> void:
	# El controlador espera finished tanto si se leen todas las páginas como si se saltan.
	_pages = pages
	_index = 0
	$Marco/Voz.text = voice
	show()
	_display()
	_next.grab_focus()


func _process(delta: float) -> void:
	if visible:
		_elapsed += delta
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _display() -> void:
	_chapter.text = _pages[_index][0]
	_body.text = _pages[_index][1]
	_next.text = "Continuar" if _index == _pages.size() - 1 else "Siguiente"
	$Marco/Pagina.text = "%d / %d" % [_index + 1, _pages.size()]


func _advance() -> void:
	_index += 1
	if _index == _pages.size():
		_finish()
	else:
		_display()


func _finish() -> void:
	hide()
	finished.emit()


func _draw() -> void:
	# La linterna y las motas se dibujan solo mientras el relato está abierto.
	draw_rect(Rect2(Vector2.ZERO, size), Color("070f1bea"))
	var center := Vector2(272, 295)
	var breath := 0.75 + 0.23 * sin(_elapsed * 2.4)
	for layer in range(10, 0, -1):
		draw_circle(center, 18.0 + layer * 9.0, Color(1.0, 0.63, 0.27, breath * 0.027), true)
	var outline := Color("d29e61")
	draw_arc(center, 73, 0, TAU, 70, Color("79664b"), 1.2, true)
	draw_arc(center + Vector2(0, -21), 12, PI, TAU, 18, outline, 2.0, true)
	draw_rect(Rect2(center + Vector2(-13, -20), Vector2(26, 40)), Color("18252e"))
	draw_rect(Rect2(center + Vector2(-10, -14), Vector2(20, 28)), Color("855e36"))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-5, 8), center + Vector2(-5, 1),
		center + Vector2(1, -10), center + Vector2(5, 1), center + Vector2(4, 8)]), Color("ffdc89"))
	draw_rect(Rect2(center + Vector2(-13, -20), Vector2(26, 40)), outline, false, 1.8)
	for mote in range(12):
		var angle := mote * TAU / 12.0 + _elapsed * 0.13
		var point := center + Vector2.from_angle(angle) * (89.0 + sin(_elapsed + mote) * 13.0)
		draw_circle(point, 1.15 + float(mote % 3) * 0.35, Color(outline, 0.26 + float(mote % 4) * 0.13), true)
