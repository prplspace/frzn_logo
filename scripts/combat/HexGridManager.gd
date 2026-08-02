extends Node

## HexGridManager handles 2D pointy-topped hex grid mathematics, distance,
## and Line of Sight (LoS) calculations using strictly typed GDScript 2.0.

@export var hex_size: Vector2 = Vector2(32.0, 32.0)

## Convert screen Vector2 coordinates to hex axial Vector2i coordinates.
func screen_to_hex(position: Vector2) -> Vector2i:
	var size: float = hex_size.x
	var q: float = (sqrt(3.0)/3.0 * position.x - 1.0/3.0 * position.y) / size
	var r: float = (2.0/3.0 * position.y) / size
	return cube_round(Vector3(q, -q - r, r))

## Convert hex axial Vector2i coordinates to screen Vector2 coordinates.
func hex_to_screen(hex: Vector2i) -> Vector2:
	var size: float = hex_size.x
	var px: float = size * (sqrt(3.0) * hex.x + sqrt(3.0)/2.0 * hex.y)
	var py: float = size * (3.0/2.0 * hex.y)
	return Vector2(px, py)

## Get exact tile distance between two hex axial coordinates.
func get_distance(hex_a: Vector2i, hex_b: Vector2i) -> int:
	var dq: int = hex_a.x - hex_b.x
	var dr: int = hex_a.y - hex_b.y
	return int((abs(dq) + abs(dr) + abs(dq + dr)) / 2)

## Get all 6 neighboring hex coordinates for a given hex.
func get_neighbors(hex: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	var directions: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
		Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)
	]
	for dir in directions:
		neighbors.append(hex + dir)
	return neighbors

## Get the line of sight (LoS) path between start and target hex.
## Returns an array of coordinates along the line, excluding start_hex, including target_hex.
## Terminated early if hitting a blocking obstacle in occupied_hexes.
func get_line_of_sight(start_hex: Vector2i, target_hex: Vector2i, occupied_hexes: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if start_hex == target_hex:
		return path

	var dist: int = get_distance(start_hex, target_hex)
	var cube_start: Vector3 = axial_to_cube(start_hex)
	var cube_target: Vector3 = axial_to_cube(target_hex)

	# Sample at high resolution to find all hexes crossed by the line (supercover).
	var num_samples: int = max(10, dist * 6)

	for i in range(1, num_samples + 1):
		var t: float = float(i) / float(num_samples)
		var current_cube: Vector3 = cube_lerp(cube_start, cube_target, t)
		var current_hex: Vector2i = cube_round(current_cube)

		# Add to path if it is not the start hex and not already in the path
		if current_hex != start_hex:
			if path.is_empty() or path[-1] != current_hex:
				path.append(current_hex)

	var result_path: Array[Vector2i] = []
	for h in path:
		# If we hit an intermediate blocking obstacle (not the target itself), terminate
		if h != target_hex and occupied_hexes.has(h):
			break
		result_path.append(h)

	return result_path

# Helper: Convert axial coordinates to cube coordinates.
func axial_to_cube(hex: Vector2i) -> Vector3:
	return Vector3(hex.x, -hex.x - hex.y, hex.y)

# Helper: Round fractional cube coordinates to nearest hex.
func cube_round(frac: Vector3) -> Vector2i:
	var rx: int = int(round(frac.x))
	var ry: int = int(round(frac.y))
	var rz: int = int(round(frac.z))

	var x_diff: float = abs(rx - frac.x)
	var y_diff: float = abs(ry - frac.y)
	var z_diff: float = abs(rz - frac.z)

	if x_diff > y_diff and x_diff > z_diff:
		rx = -ry - rz
	elif y_diff > z_diff:
		ry = -rx - rz
	else:
		rz = -rx - ry

	return Vector2i(rx, rz)

# Helper: Linear interpolation in 3D.
func cube_lerp(a: Vector3, b: Vector3, t: float) -> Vector3:
	return Vector3(
		lerp(a.x, b.x, t),
		lerp(a.y, b.y, t),
		lerp(a.z, b.z, t)
	)
