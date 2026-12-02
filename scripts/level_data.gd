extends RefCounted

const WORLD_WIDTH: int = 6000
const SPAWN := Vector2(120, 508)
const CHECKPOINT := Vector2(2664, 508)
const GOAL := Vector2(5832, 508)

# Each rectangle uses 48-pixel tiles. The floor extends below the camera.
const TERRAIN: Array[Rect2i] = [
	# The shore
	Rect2i(0, 11, 12, 3),
	Rect2i(5, 9, 3, 1),
	Rect2i(14, 11, 9, 3),
	Rect2i(15, 9, 2, 1),
	Rect2i(23, 10, 3, 4),
	Rect2i(26, 11, 6, 3),

	# The flooded ruins
	Rect2i(35, 12, 8, 2),
	Rect2i(38, 10, 3, 1),
	Rect2i(43, 11, 7, 3),
	Rect2i(52, 11, 10, 3),
	Rect2i(62, 10, 2, 4),
	Rect2i(64, 9, 3, 5),
	Rect2i(67, 10, 3, 4),
	Rect2i(72, 10, 4, 4),

	# The lighthouse path
	Rect2i(76, 11, 11, 3),
	Rect2i(78, 9, 3, 1),
	Rect2i(90, 11, 4, 3),
	Rect2i(94, 10, 3, 4),
	Rect2i(98, 9, 4, 5),
	Rect2i(102, 10, 4, 4),
	Rect2i(108, 11, 17, 3),
	Rect2i(115, 9, 4, 1),
]

const SPIKES: Array[Rect2i] = [
	Rect2i(19, 10, 1, 1),
	Rect2i(29, 10, 1, 1),
	Rect2i(68, 9, 1, 1),
	Rect2i(83, 10, 2, 1),
	Rect2i(103, 9, 1, 1),
]

# Tile centers put lights at standing height or along the arc of a jump.
const LIGHTS: Array[Vector2i] = [
	Vector2i(3, 10), Vector2i(5, 8), Vector2i(7, 8),
	Vector2i(13, 8), Vector2i(15, 10), Vector2i(16, 8),
	Vector2i(19, 8), Vector2i(24, 9), Vector2i(28, 10),
	Vector2i(33, 8), Vector2i(36, 11), Vector2i(39, 9),
	Vector2i(46, 8), Vector2i(50, 8), Vector2i(53, 10),
	Vector2i(64, 8), Vector2i(70, 7),
	Vector2i(78, 8), Vector2i(80, 8), Vector2i(85, 10),
	Vector2i(88, 8), Vector2i(95, 9), Vector2i(98, 8),
	Vector2i(103, 7), Vector2i(117, 8),
]

# The third component is the maximum patrol distance from the spawn point.
const ENEMIES: Array[Vector3] = [
	Vector3(504, 508, 26),
	Vector3(1320, 508, 24),
	Vector3(2232, 508, 48),
	Vector3(2856, 508, 35),
	Vector3(4440, 508, 28),
	Vector3(5400, 508, 32),
]
