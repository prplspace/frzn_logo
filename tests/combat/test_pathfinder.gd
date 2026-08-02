extends "res://addons/gut/test.gd"

const PathfinderClass = preload("res://scripts/combat/Pathfinder.gd")

var pathfinder: Node
var grid_data: Dictionary

func before_each() -> void:
	pathfinder = PathfinderClass.new()
	add_child(pathfinder)
	grid_data = {}

func after_each() -> void:
	pathfinder.queue_free()

## Test 1: Simple unobstructed pathfinding and exact distance/costs.
func test_simple_path() -> void:
	# From (0, 0) to (3, 0)
	# Path should be [(1, 0), (2, 0), (3, 0)] (length 3, cost 6 AP/Fatigue)
	var path = pathfinder.get_movement_path(
		Vector2i(0, 0),
		Vector2i(3, 0),
		10, # 10 AP
		10, # 10 Fatigue
		grid_data
	)
	assert_eq(path.size(), 3, "Unobstructed path should have exactly 3 steps")
	assert_eq(path[0], Vector2i(1, 0))
	assert_eq(path[1], Vector2i(2, 0))
	assert_eq(path[2], Vector2i(3, 0))

## Test 2: AP and Fatigue truncation.
func test_path_truncation() -> void:
	# From (0, 0) to (4, 0). Length 4, cost 8.
	# With 5 AP and 10 Fatigue: should truncate after 2 steps (4 AP spent).
	var path_ap_limit = pathfinder.get_movement_path(
		Vector2i(0, 0),
		Vector2i(4, 0),
		5, # 5 AP available
		10, # 10 Fatigue available
		grid_data
	)
	assert_eq(path_ap_limit.size(), 2, "Path should be truncated to 2 steps due to 5 AP limit")
	assert_eq(path_ap_limit[-1], Vector2i(2, 0))

	# With 10 AP and 5 Fatigue: should truncate after 2 steps (4 Fatigue spent).
	var path_fatigue_limit = pathfinder.get_movement_path(
		Vector2i(0, 0),
		Vector2i(4, 0),
		10, # 10 AP available
		5, # 5 Fatigue available
		grid_data
	)
	assert_eq(path_fatigue_limit.size(), 2, "Path should be truncated to 2 steps due to 5 Fatigue limit")

## Test 3: Avoiding obstacles.
func test_obstacle_avoidance() -> void:
	# From (0, 0) to (2, 0). Direct path goes through (1, 0).
	# Put an obstacle at (1, 0). Path should navigate around it, which takes 3 steps in pointy-topped hex grid.
	grid_data[Vector2i(1, 0)] = {"type": "obstacle"}

	var path = pathfinder.get_movement_path(
		Vector2i(0, 0),
		Vector2i(2, 0),
		10,
		10,
		grid_data
	)
	assert_eq(path.size(), 3, "Path around obstacle should take exactly 3 steps in hex layout")
	assert_true(path[0] != Vector2i(1, 0), "Path must not traverse the obstacle tile")
	assert_eq(path[-1], Vector2i(2, 0), "Path must end at target")

## Test 4: Zone of Control (ZoC) rules.
func test_zone_of_control() -> void:
	# Enemy is at (2, 0). This makes its neighbors ZoC tiles: (3, 0), (2, -1), (1, -1), (1, 0), (2, 1), (3, 1).
	# Let's verify that:
	# 1. We can enter a ZoC tile from a free tile. (0, 0) -> (1, 0) enters ZoC. This is allowed!
	# 2. Moving from one ZoC tile to another, or leaving a ZoC tile, is blocked.
	#    - Moving (1, 0) -> (1, -1) or (1, 0) -> (0, 0) is blocked.

	grid_data[Vector2i(2, 0)] = {"type": "entity", "faction": "enemy"}

	# Verify that (1, 0) is in ZoC
	assert_true(pathfinder.is_zoc(Vector2i(1, 0), grid_data, "player"), "(1, 0) must be adjacent to enemy and considered ZoC")

	# Case A: Move (0, 0) -> (1, 0). Start is NOT in ZoC. Target is in ZoC.
	# Entering ZoC from a free tile is allowed.
	var enter_path = pathfinder.get_movement_path(
		Vector2i(0, 0),
		Vector2i(1, 0),
		10,
		10,
		grid_data,
		false # ignore_zoc = false
	)
	assert_eq(enter_path.size(), 1, "Entering ZoC from a free tile must be allowed")
	assert_eq(enter_path[0], Vector2i(1, 0))

	# Case B: Move (1, 0) -> (0, 0). Start is in ZoC. Target is outside ZoC.
	# Leaving ZoC must be blocked when ignore_zoc is false.
	var leave_path = pathfinder.get_movement_path(
		Vector2i(1, 0),
		Vector2i(0, 0),
		10,
		10,
		grid_data,
		false # ignore_zoc = false
	)
	assert_eq(leave_path.size(), 0, "Leaving ZoC without disengage must be blocked")

	# Case C: Move (1, 0) -> (0, 0) with ignore_zoc = true (Disengage skill).
	# This must succeed.
	var disengage_path = pathfinder.get_movement_path(
		Vector2i(1, 0),
		Vector2i(0, 0),
		10,
		10,
		grid_data,
		true # ignore_zoc = true
	)
	assert_eq(disengage_path.size(), 1, "Leaving ZoC with ignore_zoc = true must be allowed")
	assert_eq(disengage_path[0], Vector2i(0, 0))
