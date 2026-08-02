extends Node

## Pathfinder handles hex-grid A* pathfinding under Zone of Control (ZoC) rules.

## Get the neighbors of a hex coordinate (pointy-topped axial).
func get_neighbors(hex: Vector2i) -> Array[Vector2i]:
	return [
		hex + Vector2i(1, 0),
		hex + Vector2i(1, -1),
		hex + Vector2i(0, -1),
		hex + Vector2i(-1, 0),
		hex + Vector2i(-1, 1),
		hex + Vector2i(0, 1)
	]

## Determine if a hex tile is in a Zone of Control (ZoC) of any conscious hostile entity.
func is_zoc(hex: Vector2i, grid_data: Dictionary, self_faction: String = "player") -> bool:
	for neighbor in get_neighbors(hex):
		if grid_data.has(neighbor):
			var cell: Dictionary = grid_data[neighbor]
			if cell.get("type") == "entity" and cell.get("faction") != self_faction:
				return true
	return false

## Calculate the shortest movement path from start to target.
## Incorporates A* algorithm, flat terrain costs (2 AP / 2 Fatigue),
## ZoC leaving restrictions, and AP/Fatigue truncation.
## The returned path excludes start and includes target (or is truncated).
func get_movement_path(
	start: Vector2i,
	target: Vector2i,
	available_ap: int,
	available_fatigue: int,
	grid_data: Dictionary,
	ignore_zoc: bool = false,
	self_faction: String = "player"
) -> Array[Vector2i]:

	if start == target:
		return []

	# If target is completely blocked, A* cannot find a path.
	if grid_data.has(target):
		var target_cell: Dictionary = grid_data[target]
		if target_cell.get("type") == "obstacle" or target_cell.get("type") == "entity":
			return [] # Target is impassable

	# Standard A* algorithm
	var open_set: Array[Vector2i] = [start]
	var came_from: Dictionary = {}

	var g_score: Dictionary = {}
	g_score[start] = 0

	var f_score: Dictionary = {}
	f_score[start] = _heuristic(start, target)

	while not open_set.is_empty():
		# Find node with lowest f_score
		var current: Vector2i = open_set[0]
		for node in open_set:
			if f_score.get(node, 999999) < f_score.get(current, 999999):
				current = node

		if current == target:
			# Reconstruct path and apply AP/Fatigue truncation
			var full_path = _reconstruct_path(came_from, current)
			return _truncate_path(full_path, available_ap, available_fatigue)

		open_set.erase(current)

		for neighbor in get_neighbors(current):
			# Check map boundaries / traversability
			if grid_data.has(neighbor):
				var cell: Dictionary = grid_data[neighbor]
				if cell.get("type") == "obstacle" or cell.get("type") == "entity":
					continue # Blocked

			# Check Zone of Control constraint:
			# If current tile is in ZoC and ignore_zoc is false, the edge to neighbor is blocked.
			if not ignore_zoc and is_zoc(current, grid_data, self_faction):
				continue # Blocked, cannot leave ZoC

			var tentative_g_score: int = g_score[current] + 2 # Cost per step is 2

			if tentative_g_score < g_score.get(neighbor, 999999):
				came_from[neighbor] = current
				g_score[neighbor] = tentative_g_score
				f_score[neighbor] = tentative_g_score + _heuristic(neighbor, target)
				if not open_set.has(neighbor):
					open_set.append(neighbor)

	return [] # No path found

func _heuristic(hex_a: Vector2i, hex_b: Vector2i) -> int:
	var dq: int = hex_a.x - hex_b.x
	var dr: int = hex_a.y - hex_b.y
	# Standard hex distance times cost per step (2)
	var dist: int = int((abs(dq) + abs(dr) + abs(dq + dr)) / 2)
	return dist * 2

func _reconstruct_path(came_from: Dictionary, current: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [current]
	while came_from.has(current):
		current = came_from[current]
		path.append(current)
	path.reverse()
	path.remove_at(0) # Exclude start hex
	return path

func _truncate_path(full_path: Array[Vector2i], max_ap: int, max_fatigue: int) -> Array[Vector2i]:
	var truncated: Array[Vector2i] = []
	var ap_spent: int = 0
	var fatigue_spent: int = 0

	for step in full_path:
		if ap_spent + 2 <= max_ap and fatigue_spent + 2 <= max_fatigue:
			ap_spent += 2
			fatigue_spent += 2
			truncated.append(step)
		else:
			break # Cannot afford further steps

	return truncated
