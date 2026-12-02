@tool
extends Node2D

@export var level_title := "El sendero"
@export_range(1152, 16000, 1) var world_width := 6000
@export var show_tutorial := false
@export var stage_tint := Color.WHITE
@export_multiline var chapter_intro := ""


func _ready() -> void:
	if not Engine.is_editor_hint():
		call_deferred("_launch_editor_preview")


func _launch_editor_preview() -> void:
	if get_tree().current_scene != self:
		return
	var scene: PackedScene = load("res://scenes/partida.tscn")
	var game := scene.instantiate()
	game.call("configure", self)
	game.connect("map_requested", _return_to_title)
	add_child(game)


func _return_to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/faro.tscn")


func terrain_rects() -> Array[Rect2]:
	return _rects($Terreno)


func hazard_rects() -> Array[Rect2]:
	return _rects($Peligros)


func fireflies() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for marker in $Luciernagas.get_children():
		if marker is Marker2D:
			points.append(to_local(marker.global_position))
	return points


func enemies() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker in $Enemigos.get_children():
		if marker is Marker2D:
			var point := to_local(marker.global_position)
			points.append(Vector3(point.x, point.y, maxf(0.0, float(marker.get_meta("patrulla", 32.0)))))
	return points


func markers_in(path: NodePath) -> Array[Marker2D]:
	var markers: Array[Marker2D] = []
	var group := get_node_or_null(path)
	if group != null:
		for marker in group.get_children():
			if marker is Marker2D:
				markers.append(marker)
	return markers


func marker(marker_path: NodePath) -> Marker2D:
	return get_node_or_null(marker_path) as Marker2D


func hide_guides() -> void:
	$Terreno.hide()
	$Peligros.hide()


func _rects(group: Node2D) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for piece in group.get_children():
		if piece is ColorRect:
			var point := to_local(piece.global_position)
			rects.append(Rect2(point, piece.size))
	return rects
