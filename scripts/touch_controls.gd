extends Control
## Controles táctiles en pantalla para dispositivos móviles y navegadores táctiles.

signal touch_activated

const STICK_CENTER := Vector2(118.0, 530.0)
const STICK_RADIUS := 66.0
const STICK_CAPTURE_RADIUS := 108.0
const STICK_KNOB_RADIUS := 26.0
const STICK_DEADZONE := 0.28
const STICK_AIM_Y := 0.38

const JUMP_CENTER := Vector2(1058.0, 502.0)
const JUMP_RADIUS := 48.0
const JUMP_HIT_RADIUS := 62.0

const DASH_CENTER := Vector2(952.0, 558.0)
const DASH_RADIUS := 42.0
const DASH_HIT_RADIUS := 56.0

const INK := Color("eef7f0")
const GOLD := Color("ffda87")
const DASH_READY_COLOR := Color("94f0e5")
const MUTED := Color("637286")

var _enabled := false
var _dash_ready := true

var _stick_touch := -1
var _stick_vector := Vector2.ZERO
var _jump_touch := -1
var _dash_touch := -1

var _held_actions: Dictionary[StringName, bool] = {
	&"move_left": false,
	&"move_right": false,
	&"aim_up": false,
	&"aim_down": false,
	&"jump": false,
	&"dash": false,
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)
	_enabled = _detect_touch_device()
	visible = _enabled


func is_touch_enabled() -> bool:
	return _enabled


func set_dash_ready(ready: bool) -> void:
	if _dash_ready != ready:
		_dash_ready = ready
		if _enabled:
			queue_redraw()


func release_all() -> void:
	_stick_touch = -1
	_stick_vector = Vector2.ZERO
	_jump_touch = -1
	_dash_touch = -1
	for action: StringName in _held_actions.keys():
		_set_action(action, false)
	queue_redraw()


func _detect_touch_device() -> bool:
	return (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("mobile")
		or OS.has_feature("web_android")
		or OS.has_feature("web_ios")
	)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		release_all()


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not _enabled:
		_enabled = true
		visible = true
		touch_activated.emit()
		queue_redraw()
	if not is_visible_in_tree():
		return

	var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * (event as InputEventFromWindow).position

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _stick_touch == -1 and local_pos.distance_to(STICK_CENTER) <= STICK_CAPTURE_RADIUS:
				_stick_touch = touch.index
				_update_stick(local_pos)
				get_viewport().set_input_as_handled()
			elif _jump_touch == -1 and local_pos.distance_to(JUMP_CENTER) <= JUMP_HIT_RADIUS:
				_jump_touch = touch.index
				_set_action(&"jump", true)
				queue_redraw()
				get_viewport().set_input_as_handled()
			elif _dash_touch == -1 and local_pos.distance_to(DASH_CENTER) <= DASH_HIT_RADIUS:
				_dash_touch = touch.index
				_set_action(&"dash", true)
				queue_redraw()
				get_viewport().set_input_as_handled()
		else:
			if touch.index == _stick_touch:
				_stick_touch = -1
				_stick_vector = Vector2.ZERO
				_sync_stick_actions()
				queue_redraw()
				get_viewport().set_input_as_handled()
			elif touch.index == _jump_touch:
				_jump_touch = -1
				_set_action(&"jump", false)
				queue_redraw()
				get_viewport().set_input_as_handled()
			elif touch.index == _dash_touch:
				_dash_touch = -1
				_set_action(&"dash", false)
				queue_redraw()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_touch:
			_update_stick(local_pos)
			get_viewport().set_input_as_handled()


func _update_stick(local_pos: Vector2) -> void:
	var offset := local_pos - STICK_CENTER
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_stick_vector = offset
	_sync_stick_actions()
	queue_redraw()


func _sync_stick_actions() -> void:
	var norm := _stick_vector / STICK_RADIUS
	_set_action(&"move_left", norm.x < -STICK_DEADZONE)
	_set_action(&"move_right", norm.x > STICK_DEADZONE)
	_set_action(&"aim_up", norm.y < -STICK_AIM_Y)
	_set_action(&"aim_down", norm.y > STICK_AIM_Y)


func _set_action(action: StringName, pressed: bool) -> void:
	if _held_actions[action] == pressed:
		return
	_held_actions[action] = pressed
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _draw() -> void:
	if not _enabled:
		return
	_draw_stick()
	_draw_action_button(
		JUMP_CENTER,
		JUMP_RADIUS,
		"SALTAR",
		_jump_touch != -1,
		GOLD
	)
	_draw_action_button(
		DASH_CENTER,
		DASH_RADIUS,
		"IMPULSO",
		_dash_touch != -1,
		DASH_READY_COLOR if _dash_ready else MUTED
	)


func _draw_stick() -> void:
	var active := _stick_touch != -1
	var base_fill := Color(0.039, 0.11, 0.157, 0.56 if active else 0.42)
	var border_color := Color(GOLD if active else Color("548086"), 0.85 if active else 0.65)
	draw_circle(STICK_CENTER, STICK_RADIUS, base_fill)
	draw_arc(STICK_CENTER, STICK_RADIUS, 0.0, TAU, 48, border_color, 2.0, true)

	# Marcas direccionales sutiles para orientar el salto y el impulso en 8 direcciones.
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var p := STICK_CENTER + dir * (STICK_RADIUS - 12.0)
		draw_circle(p, 2.5, Color(INK, 0.35))

	var knob_pos := STICK_CENTER + _stick_vector
	var knob_fill := Color(GOLD, 0.85) if active else Color(INK, 0.42)
	var knob_ring := Color(GOLD, 0.95) if active else Color(INK, 0.65)
	draw_circle(knob_pos, STICK_KNOB_RADIUS, knob_fill)
	draw_arc(knob_pos, STICK_KNOB_RADIUS, 0.0, TAU, 32, knob_ring, 1.8, true)


func _draw_action_button(center: Vector2, radius: float, label: String, pressed: bool, accent: Color) -> void:
	var fill := Color(accent, 0.34) if pressed else Color(0.039, 0.11, 0.157, 0.48)
	var ring := Color(accent, 0.95 if pressed else 0.72)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 40, ring, 2.2 if pressed else 1.8, true)

	var font := ThemeDB.fallback_font
	if font != null:
		var font_size := 13
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var text_pos := center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.35)
		draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(INK, 0.95))
