extends CanvasLayer

signal start_requested
signal pause_requested
signal restart_requested
signal mute_requested

const INK := Color("eef7f0")
const MUTED := Color("a9c5c1")
const GOLD := Color("ffda87")
const DARK := Color("091923")

var _root: Control
var _hud: Control
var _cover: Control
var _count: Label
var _toast: Label
var _hint: Label
var _mute_button: Button
var _fade: ColorRect
var _display_font := SystemFont.new()
var _toast_time := 0.0
var _muted := false


func _ready() -> void:
	layer = 10
	_display_font.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif"])
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_make_hud()
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.055, 0.078, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.hide()


func _process(delta: float) -> void:
	_toast_time = maxf(0.0, _toast_time - delta)
	_toast.modulate.a = minf(1.0, _toast_time * 2.0)
	_fade.color.a = move_toward(_fade.color.a, 0.0, delta * 1.8)


func show_title() -> void:
	_new_cover(Color(0.015, 0.055, 0.085, 0.15))
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.49, 0.85])
	gradient.colors = PackedColorArray([Color("091a27"), Color("0b202acc"), Color("0b202a00")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(1.0, 0.0)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_label(_cover, "✦", Rect2(83, 104, 24, 28), 23, GOLD)
	_label(_cover, "EL BOSQUE DE LA COSTA", Rect2(117, 106, 340, 25), 15, GOLD)
	_label(_cover, "Faro de", Rect2(79, 139, 570, 99), 85, INK, true)
	_label(_cover, "Bruma", Rect2(78, 219, 570, 106), 97, INK, true)
	var rule := ColorRect.new()
	rule.color = Color("d9af63")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_cover, rule, Rect2(87, 339, 49, 2))
	_label(_cover, "El faro se apagó. Cruza el bosque entre la niebla\ny devuélvele la luz a la costa.",
		Rect2(86, 355, 510, 65), 20, MUTED)
	_button(_cover, "Comenzar", Rect2(86, 447, 209, 56), true, start_requested.emit)
	_label(_cover, "A / D  o  ← / →   Moverse       ESPACIO   Saltar", Rect2(86, 518, 490, 38), 15, MUTED)


func show_gameplay() -> void:
	if is_instance_valid(_cover):
		_cover.queue_free()
		_cover = null
		_mute_button = null
	_hud.show()


func show_pause() -> void:
	_new_cover(Color(0.025, 0.062, 0.086, 0.73))
	var panel := _panel(_cover, Rect2(355, 146, 442, 356), Color("0d232e"), Color("3a5a60"), 19)
	_label(panel, "FARO DE BRUMA", Rect2(34, 30, 372, 24), 13, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_label(panel, "En pausa", Rect2(34, 57, 372, 63), 47, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_button(panel, "Continuar", Rect2(55, 140, 332, 49), true, pause_requested.emit)
	_button(panel, "Reiniciar recorrido", Rect2(55, 199, 332, 47), false, restart_requested.emit)
	_mute_button = _button(panel, _mute_label(), Rect2(55, 255, 332, 44), false, mute_requested.emit)
	_label(panel, "ESC  ·  VOLVER AL JUEGO", Rect2(34, 315, 372, 22), 12, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)


func show_victory(count: int, total: int, falls: int, elapsed: float) -> void:
	_new_cover(Color(0.024, 0.061, 0.085, 0.64))
	var panel := _panel(_cover, Rect2(326, 133, 500, 382), Color("0d232e"), Color("826a4a"), 19)
	_label(panel, "✦", Rect2(25, 23, 450, 31), 24, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_label(panel, "El faro vuelve a brillar", Rect2(18, 60, 464, 69), 42, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(panel, "La costa ya tiene una luz que seguir.", Rect2(24, 132, 452, 27), 17, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	var seconds := int(elapsed)
	var time_text := "%02d:%02d" % [int(seconds / 60.0), seconds % 60]
	var summary := "%d/%d luciérnagas    ·    %s    ·    %d caídas" % [count, total, time_text, falls]
	_panel(panel, Rect2(35, 184, 430, 53), Color("112d39"), Color("30505a"), 10)
	_label(panel, summary, Rect2(35, 184, 430, 53), 16, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_button(panel, "Volver a jugar", Rect2(104, 270, 292, 53), true, restart_requested.emit)
	_label(panel, "ENTER  ·  VOLVER A JUGAR", Rect2(34, 336, 432, 21), 12, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)


func update_score(count: int, total: int) -> void:
	_count.text = "%02d / %02d" % [count, total]


func update_hint(player_x: float, checkpoint: bool) -> void:
	_hint.modulate.a = 1.0 - smoothstep(415.0, 720.0, player_x)
	if checkpoint:
		_hint.modulate.a = 0.0


func notify(message: String) -> void:
	_toast.text = message
	_toast_time = 3.2


func clear_notification() -> void:
	_toast_time = 0.0
	_toast.modulate.a = 0.0


func flash_respawn() -> void:
	_fade.color.a = 0.94


func set_muted(is_muted: bool) -> void:
	_muted = is_muted
	if is_instance_valid(_mute_button):
		_mute_button.text = _mute_label()


func _mute_label() -> String:
	return "Sonido desactivado" if _muted else "Sonido activado"


func _make_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var score := _panel(_hud, Rect2(27, 24, 195, 57), Color("0a1c28eb"), Color("3c6268"), 11)
	_label(score, "✦", Rect2(12, 9, 27, 37), 25, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_label(score, "LUCIÉRNAGAS", Rect2(47, 7, 137, 20), 11, MUTED)
	_count = _label(score, "00 / 00", Rect2(47, 25, 137, 23), 20, INK)
	_button(_hud, "Ⅱ   Pausa", Rect2(1014, 27, 110, 47), false, pause_requested.emit)
	_toast = _label(_hud, "", Rect2(250, 31, 652, 43), 18, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_constant_override("outline_size", 7)
	_toast.add_theme_color_override("font_outline_color", DARK)
	_hint = _label(_hud, "A / D  o  ← / →   Moverse      ·      ESPACIO   Saltar",
		Rect2(29, 598, 710, 27), 15, INK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", DARK)


func _new_cover(tint: Color) -> void:
	_hud.hide()
	if is_instance_valid(_cover):
		_cover.queue_free()
	_cover = ColorRect.new()
	_cover.color = tint
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(parent: Control, message: String, rect: Rect2, size: int, color: Color,
		display := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	if display:
		label.add_theme_font_override("font", _display_font)
	_place(parent, label, rect)
	return label


func _button(parent: Control, caption: String, rect: Rect2, primary: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17 if primary else 15)
	button.add_theme_color_override("font_color", DARK if primary else INK)
	button.add_theme_color_override("font_hover_color", DARK if primary else INK)
	button.add_theme_color_override("font_pressed_color", DARK if primary else INK)
	button.add_theme_color_override("font_focus_color", DARK if primary else INK)
	button.add_theme_stylebox_override("normal", _style(Color("ffda87") if primary else Color("112c39"),
		Color("ffda87") if primary else Color("3a5b64"), 10))
	button.add_theme_stylebox_override("hover", _style(Color("ffe9b2") if primary else Color("1c4150"), GOLD, 10))
	button.add_theme_stylebox_override("pressed", _style(Color("d6ab5d") if primary else Color("0b1e29"), GOLD, 10))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("fff1bb"), 10))
	button.pressed.connect(action)
	_place(parent, button, rect)
	return button


func _panel(parent: Control, rect: Rect2, fill: Color, border: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fill, border, radius))
	_place(parent, panel, rect)
	return panel


func _style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size
