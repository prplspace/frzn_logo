extends "res://addons/gut/test.gd"

const HexGridManagerClass = preload("res://scripts/combat/HexGridManager.gd")

var manager: Node

func before_each() -> void:
	manager = HexGridManagerClass.new()
	add_child(manager)

func after_each() -> void:
	manager.queue_free()

## Case 1: Distance between identical hexes is 0.
func test_distance_self() -> void:
	var hex = Vector2i(0, 0)
	assert_eq(manager.get_distance(hex, hex), 0, "Distance to self must be 0")

## Case 2: Distance between adjacent hexes is 1.
func test_distance_adjacent() -> void:
	var hex_a = Vector2i(0, 0)
	var neighbors = manager.get_neighbors(hex_a)
	assert_eq(neighbors.size(), 6, "A hex must have exactly 6 neighbors")
	for neighbor in neighbors:
		assert_eq(manager.get_distance(hex_a, neighbor), 1, "Distance to neighbor must be 1")

## Case 3: High distance calculations with positive and negative coordinates.
func test_distance_large() -> void:
	var hex_a = Vector2i(10, -5)
	var hex_b = Vector2i(-10, 5)
	# dq = 20, dr = -10. distance = (20 + 10 + 10) / 2 = 20.
	assert_eq(manager.get_distance(hex_a, hex_b), 20, "Distance between (10, -5) and (-10, 5) must be 20")

## Case 4: Screen to Hex and Hex to Screen roundtrip conversions.
func test_screen_hex_roundtrip() -> void:
	var test_cases: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(1, 0),
		Vector2i(-1, 2),
		Vector2i(5, -12),
		Vector2i(-20, -30)
	]
	for hex in test_cases:
		var screen_pos = manager.hex_to_screen(hex)
		var rounded_hex = manager.screen_to_hex(screen_pos)
		assert_eq(rounded_hex, hex, "Roundtrip conversion for hex %s should be exact" % str(hex))

## Case 5: Neighbors correctness for standard origin and offset hexes.
func test_neighbors_accuracy() -> void:
	var hex = Vector2i(5, -3)
	var expected_neighbors: Array[Vector2i] = [
		Vector2i(6, -3), Vector2i(6, -4), Vector2i(5, -4),
		Vector2i(4, -3), Vector2i(4, -2), Vector2i(5, -2)
	]
	var actual_neighbors = manager.get_neighbors(hex)
	for expected in expected_neighbors:
		assert_true(actual_neighbors.has(expected), "Neighbors must contain %s" % str(expected))

## Case 6: Line of Sight clear and blocked scenarios.
func test_line_of_sight() -> void:
	var start = Vector2i(0, 0)
	var target = Vector2i(3, 0)

	# Clear LoS: should yield [(1, 0), (2, 0), (3, 0)]
	var occupied_empty: Dictionary = {}
	var clear_los = manager.get_line_of_sight(start, target, occupied_empty)
	assert_eq(clear_los.size(), 3, "Clear LoS path must have size 3")
	assert_eq(clear_los[0], Vector2i(1, 0))
	assert_eq(clear_los[1], Vector2i(2, 0))
	assert_eq(clear_los[2], Vector2i(3, 0))

	# Blocked LoS at (2, 0): should terminate and only return [(1, 0)]
	var dummy_obstacle = Node.new()
	var occupied_blocked: Dictionary = {
		Vector2i(2, 0): dummy_obstacle
	}
	var blocked_los = manager.get_line_of_sight(start, target, occupied_blocked)
	assert_eq(blocked_los.size(), 1, "Blocked LoS must terminate before the obstacle")
	assert_eq(blocked_los[0], Vector2i(1, 0))

	# Target is occupied: target itself shouldn't block us from seeing/hitting it
	var occupied_target: Dictionary = {
		Vector2i(3, 0): dummy_obstacle
	}
	var target_occupied_los = manager.get_line_of_sight(start, target, occupied_target)
	assert_eq(target_occupied_los.size(), 3, "LoS to occupied target should succeed")

	dummy_obstacle.free()
