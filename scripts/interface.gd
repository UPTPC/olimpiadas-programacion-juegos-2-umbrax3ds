extends CanvasLayer
## Marcador y pantallas del nivel. Recibe señales del juego y devuelve acciones de menú.

signal pause_requested
signal restart_requested
signal mute_requested
signal map_requested

const INK := Color("eef7f0")
const MUTED := Color("a9c5c1")
const GOLD := Color("ffda87")
const DARK := Color("091923")
const TouchControls := preload("res://scripts/touch_controls.gd")

var _root: Control
var _hud: Control
var _cover: Control
var _count: Label
var _toast: Label
var _hint: Label
var _mute_button: Button
var _fade: ColorRect
var _boss_panel: Panel
var _boss_bar: ProgressBar
var _light_slots: HBoxContainer
var _shown_light := -1
var _dash_text: Label
var _chapter_panel: Panel
var _chapter_title: Label
var _chapter_line: Label
var _chapter_time := 0.0
var _result_button: Button
var _display_font := SystemFont.new()
var _toast_time := 0.0
var _muted := false
var _touch_controls: TouchControls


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
	# Los controles quietos conservan su estado. Solo se actualizan los fundidos en curso.
	if _toast_time > 0.0:
		_toast_time = maxf(0.0, _toast_time - delta)
		_toast.modulate.a = minf(1.0, _toast_time * 2.0)
	if _fade.color.a > 0.0:
		_fade.color.a = move_toward(_fade.color.a, 0.0, delta * 1.8)
	if _chapter_time > 0.0:
		_chapter_time = maxf(0.0, _chapter_time - delta)
		_chapter_panel.modulate.a = minf(1.0, _chapter_time * 1.5)


func show_gameplay() -> void:
	if is_instance_valid(_cover):
		_cover.queue_free()
		_cover = null
		_mute_button = null
		_result_button = null
	_hud.show()


func show_pause(level_title: String) -> void:
	_new_cover(Color(0.025, 0.062, 0.086, 0.73))
	var panel := _panel(_cover, Rect2(355, 129, 442, 390), Color("0d232e"), Color("3a5a60"), 14)
	_label(panel, level_title, Rect2(34, 24, 372, 24), 15, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_label(panel, "En pausa", Rect2(34, 54, 372, 63), 43, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var resume := _button(panel, "Continuar", Rect2(55, 131, 332, 46), true, pause_requested.emit)
	_button(panel, "Reiniciar nivel", Rect2(55, 187, 332, 45), false, restart_requested.emit)
	_button(panel, "Volver al mapa", Rect2(55, 242, 332, 45), false, map_requested.emit)
	_mute_button = _button(panel, _mute_label(), Rect2(55, 297, 332, 45), false, mute_requested.emit)
	_label(panel, "ESC  ·  VOLVER AL JUEGO", Rect2(34, 353, 372, 22), 12, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	resume.grab_focus()


func show_victory(level_title: String, finale: bool, count: int, total: int, falls: int, elapsed: float) -> void:
	_new_cover(Color(0.024, 0.061, 0.085, 0.64))
	var panel := _panel(_cover, Rect2(326, 139, 500, 370), Color("0d232e"), Color("826a4a"), 14)
	_label(panel, level_title, Rect2(25, 23, 450, 27), 16, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	var headline := "El faro vuelve a brillar" if finale else "Nivel superado"
	_label(panel, headline, Rect2(18, 58, 464, 69), 42, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var seconds := int(elapsed)
	var time_text := "%02d:%02d" % [int(seconds / 60.0), seconds % 60]
	var summary := "%d/%d luciérnagas    ·    %s    ·    %d caídas" % [count, total, time_text, falls]
	_panel(panel, Rect2(35, 153, 430, 53), Color("112d39"), Color("30505a"), 10)
	_label(panel, summary, Rect2(35, 153, 430, 53), 16, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_result_button = _button(panel, "Volver al mapa", Rect2(85, 233, 330, 48), true, map_requested.emit)
	_button(panel, "Repetir nivel", Rect2(85, 291, 330, 45), false, restart_requested.emit)
	focus_result()


func focus_result() -> void:
	if is_instance_valid(_result_button):
		_result_button.grab_focus()


func set_boss_health(health: int, maximum: int) -> void:
	_boss_bar.max_value = maximum
	_boss_bar.value = health
	_boss_panel.show()
	_toast.position.y = 88.0


func hide_boss_health() -> void:
	_boss_panel.hide()
	_toast.position.y = 31.0


func update_score(count: int, total: int) -> void:
	_count.text = "%02d / %02d" % [count, total]


func update_light(current: int, maximum: int) -> void:
	var count := _light_slots.get_child_count()
	if count == maximum and current == _shown_light:
		return
	# Recibir un golpe cambia el símbolo de cada carga sin reconstruir el HUD.
	for index in range(count - 1, maximum - 1, -1):
		var extra := _light_slots.get_child(index)
		_light_slots.remove_child(extra)
		extra.queue_free()
	for index in range(count, maximum):
		var slot := Label.new()
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.custom_minimum_size.x = 22.0
		slot.add_theme_font_size_override("font_size", 23)
		_light_slots.add_child(slot)
	for index in maximum:
		var slot := _light_slots.get_child(index) as Label
		slot.text = "✦" if index < current else "✧"
		slot.add_theme_color_override("font_color", GOLD if index < current else Color("637286"))
	_shown_light = current


func update_dash(ready: bool) -> void:
	_dash_text.text = "IMPULSO LISTO" if ready else "IMPULSO AGOTADO"
	_dash_text.add_theme_color_override("font_color", Color("94f0e5") if ready else MUTED)
	if is_instance_valid(_touch_controls):
		_touch_controls.set_dash_ready(ready)


func show_chapter(title: String, line: String) -> void:
	if line.is_empty():
		return
	_chapter_title.text = title
	_chapter_line.text = line
	_chapter_time = 5.9


func update_hint(player_x: float, checkpoint: bool, tutorial: bool) -> void:
	_hint.modulate.a = 1.0 - smoothstep(415.0, 720.0, player_x)
	if checkpoint or not tutorial or _chapter_time > 0.0 or (is_instance_valid(_touch_controls) and _touch_controls.is_touch_enabled()):
		_hint.modulate.a = 0.0


func notify(message: String) -> void:
	_toast.text = message
	_toast_time = clampf(2.55 + message.length() * 0.027, 3.2, 6.1)


func clear_notification() -> void:
	_toast_time = 0.0
	_toast.modulate.a = 0.0


func flash_respawn() -> void:
	_fade.color = Color(0.02, 0.055, 0.078, 0.94)


func flash_hit() -> void:
	_fade.color = Color(0.52, 0.17, 0.13, 0.28)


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
	var score := _panel(_hud, Rect2(27, 24, 222, 75), Color("0a1c28eb"), Color("3c6268"), 11)
	_label(score, "LUZ", Rect2(13, 6, 36, 23), 13, GOLD)
	_light_slots = HBoxContainer.new()
	_light_slots.add_theme_constant_override("separation", 0)
	_place(score, _light_slots, Rect2(47, 3, 164, 30))
	_label(score, "LUCIÉRNAGAS", Rect2(13, 41, 111, 25), 12, MUTED)
	_count = _label(score, "00 / 00", Rect2(128, 39, 82, 28), 19, INK)
	var dash_badge := _panel(_hud, Rect2(27, 105, 168, 30), Color("0a1c28de"), Color("3c6268"), 7)
	_dash_text = _label(dash_badge, "", Rect2(12, 0, 144, 30), 12, MUTED)
	update_dash(true)
	_button(_hud, "Ⅱ   Pausa", Rect2(1014, 27, 110, 47), false, pause_requested.emit)
	_toast = _label(_hud, "", Rect2(266, 29, 613, 52), 17, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_constant_override("outline_size", 7)
	_toast.add_theme_color_override("font_outline_color", DARK)
	_hint = _label(_hud, "A / D  Moverse     ·     ESPACIO  Saltar     ·     MAYÚS  Impulso",
		Rect2(29, 598, 710, 27), 15, INK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", DARK)
	_boss_panel = _panel(_hud, Rect2(364, 23, 424, 58), Color("0a1c28f0"), Color("735779"), 9)
	_label(_boss_panel, "Guardián de la Bruma", Rect2(14, 5, 396, 25), 16, INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.add_theme_stylebox_override("background", _style(Color("263946"), Color("47616a"), 4))
	_boss_bar.add_theme_stylebox_override("fill", _style(Color("ae7eaa"), Color("d59dca"), 4))
	_place(_boss_panel, _boss_bar, Rect2(16, 35, 392, 11))
	hide_boss_health()
	_chapter_panel = _panel(_hud, Rect2(218, 548, 716, 73), Color("091b28f1"), Color("50616b"), 9)
	_chapter_title = _label(_chapter_panel, "", Rect2(20, 6, 676, 27), 19, GOLD, true)
	_chapter_line = _label(_chapter_panel, "", Rect2(20, 33, 676, 30), 15, INK)
	_chapter_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chapter_panel.modulate.a = 0.0
	_touch_controls = TouchControls.new()
	_touch_controls.touch_activated.connect(_on_touch_activated)
	_hud.add_child(_touch_controls)
	if _touch_controls.is_touch_enabled():
		_hint.visible = false


func _on_touch_activated() -> void:
	if is_instance_valid(_hint):
		_hint.visible = false


func _new_cover(tint: Color) -> void:
	# La pausa y el resultado reutilizan el mismo espacio por encima del HUD.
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
