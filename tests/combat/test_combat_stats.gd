extends "res://addons/gut/test.gd"

const CombatStatsClass = preload("res://scripts/combat/components/CombatStats.gd")
const TurnManagerClass = preload("res://scripts/combat/TurnManager.gd")

var stats: Node
var parent_node: Node
var turn_manager: Node

func before_each() -> void:
	parent_node = Node.new()
	parent_node.name = "TestEntity"

	stats = CombatStatsClass.new()
	stats.name = "CombatStats"

	parent_node.add_child(stats)
	add_child(parent_node)

	turn_manager = TurnManagerClass.new()
	add_child(turn_manager)

func after_each() -> void:
	turn_manager.queue_free()
	parent_node.queue_free()

## Test dynamic resource injection and resource limits.
func test_resource_limits_and_injection() -> void:
	# Inject custom dynamic test values to avoid hardcoded constants in production
	stats.max_ap = 10
	stats.current_ap = 10
	stats.max_fatigue = 50
	stats.current_fatigue = 40
	stats.fatigue_recovery_rate = 12

	# Verify initial affordability
	assert_true(stats.can_afford_action(5, 5), "Should afford action within limits")
	assert_false(stats.can_afford_action(11, 0), "Should not afford if AP cost exceeds AP")
	assert_false(stats.can_afford_action(1, 15), "Should not afford if fatigue cost overflows max_fatigue")

	# Consume resources
	stats.consume_resources(8, 8)
	assert_eq(stats.current_ap, 2, "AP should decrease by 8")
	assert_eq(stats.current_fatigue, 48, "Fatigue should increase by 8")

	# AP cannot drop below 0
	stats.consume_resources(5, 5)
	assert_eq(stats.current_ap, 0, "AP must be clamped to 0")
	assert_eq(stats.current_fatigue, 50, "Fatigue must be capped at max_fatigue (50)")

## Test recovery connection on TURN_START signal
func test_turn_start_recovery() -> void:
	stats.max_ap = 9
	stats.current_ap = 3
	stats.max_fatigue = 100
	stats.current_fatigue = 40
	stats.fatigue_recovery_rate = 15

	stats.connect_to_turn_manager(turn_manager)

	# Scenario A: Turn starts for a DIFFERENT entity -> no recovery should happen
	var other_entity = Node.new()
	other_entity.name = "OtherEntity"
	add_child(other_entity)

	turn_manager.emit_signal("turn_started", other_entity)
	assert_eq(stats.current_ap, 3, "AP should not change for other entity's turn")
	assert_eq(stats.current_fatigue, 40, "Fatigue should not change for other entity's turn")

	other_entity.queue_free()

	# Scenario B: Turn starts for OUR parent entity -> recovery should happen
	turn_manager.emit_signal("turn_started", parent_node)
	assert_eq(stats.current_ap, 9, "AP should recover to max_ap")
	assert_eq(stats.current_fatigue, 25, "Fatigue should reduce by recovery rate (40 - 15 = 25)")

	# Scenario C: Verify clamping during recovery (Fatigue cannot go below 0)
	stats.current_fatigue = 5
	stats.recover_turn_resources()
	assert_eq(stats.current_fatigue, 0, "Fatigue recovery must clamp to minimum of 0")
