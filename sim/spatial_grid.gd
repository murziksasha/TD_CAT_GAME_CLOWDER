# Clowder: Alley Siege - Deterministic 2D Spatial Hash Grid
# Rebuilt once per 30 Hz sim tick to turn O(N*M) targeting and projectile collision
# into fast local cell queries while caching unit world positions once per tick.
class_name SimSpatialGrid
extends RefCounted

const CELL_SIZE: float = 96.0
const INV_CELL_SIZE: float = 1.0 / CELL_SIZE
const KEY_STRIDE: int = 4096

var cells: Dictionary = {} # int cell_key -> Array of SimUnit
var unit_positions: Dictionary = {} # int unit_id -> Vector2

func clear() -> void:
	cells.clear()
	unit_positions.clear()

static func cell_key(cx: int, cy: int) -> int:
	return (cx + 2048) * KEY_STRIDE + (cy + 2048)

func insert_unit(unit: Variant, pos: Vector2) -> void:
	if unit == null or not unit.is_alive:
		return
	unit_positions[unit.id] = pos
	var cx := int(floor(pos.x * INV_CELL_SIZE))
	var cy := int(floor(pos.y * INV_CELL_SIZE))
	var key := cell_key(cx, cy)
	if cells.has(key):
		(cells[key] as Array).append(unit)
	else:
		cells[key] = [unit]

func get_pos(unit_id: int) -> Vector2:
	return unit_positions.get(unit_id, Vector2.ZERO)

func has_pos(unit_id: int) -> bool:
	return unit_positions.has(unit_id)

func query_radius(center: Vector2, radius: float) -> Array:
	var min_cx := int(floor((center.x - radius) * INV_CELL_SIZE))
	var max_cx := int(floor((center.x + radius) * INV_CELL_SIZE))
	var min_cy := int(floor((center.y - radius) * INV_CELL_SIZE))
	var max_cy := int(floor((center.y + radius) * INV_CELL_SIZE))
	var out: Array = []
	for cx in range(min_cx, max_cx + 1):
		for cy in range(min_cy, max_cy + 1):
			var key := cell_key(cx, cy)
			if cells.has(key):
				var bucket: Array = cells[key]
				for u in bucket:
					out.append(u)
	return out
