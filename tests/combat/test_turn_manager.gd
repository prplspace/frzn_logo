extends "res://addons/gut/test.gd"

const TurnManagerClass = preload("res://scripts/combat/TurnManager.gd")
const CombatStatsClass = preload("res://scripts/combat/components/CombatStats.gd")

var turn_manager: Node

func before_each() -> void:
	turn_manager = TurnManagerClass.new()
	add_child(turn_manager)

func after_each() -> void:
	for entity in turn_manager.registered_entities:
		if is_instance_valid(entity):
			entity.queue_free()
	turn_manager.queue_free()

func _create_dummy_entity(entity_name: String, init: int, hp: int = 100) -> Node:
	var entity = Node.new()
	entity.name = entity_name
	var stats = CombatStatsClass.new()
	stats.name = "CombatStats"
	stats.initiative = init
	stats.current_hp = hp
	entity.add_child(stats)
	add_child(entity)
	return entity

## Test registration and unregistration
func test_registration() -> void:
	var entity1 = _create_dummy_entity("Hero", 60)
	turn_manager.register_entity(entity1)
	assert_eq(turn_manager.registered_entities.size(), 1)

	turn_manager.unregister_entity(entity1)
	assert_eq(turn_manager.registered_entities.size(), 0)

## Test initiative queue sorting
func test_initiative_sorting() -> void:
	var entity_mid = _create_dummy_entity("Mid", 50)
	var entity_high = _create_dummy_entity("High", 80)
	var entity_low = _create_dummy_entity("Low", 20)

	turn_manager.register_entity(entity_mid)
	turn_manager.register_entity(entity_high)
	turn_manager.register_entity(entity_low)

	watch_signals(turn_manager)
	turn_manager.start_combat()

	# High should be first, Mid second, Low third
	assert_eq(turn_manager.current_entity, entity_high, "Highest initiative must go first")

	turn_manager.end_turn() # High ends, Mid starts
	assert_eq(turn_manager.current_entity, entity_mid, "Middle initiative must go second")

	turn_manager.end_turn() # Mid ends, Low starts
	assert_eq(turn_manager.current_entity, entity_low, "Lowest initiative must go third")

## Test that dead entities (HP = 0) are excluded
func test_dead_entities_ignored() -> void:
	var alive = _create_dummy_entity("Alive", 60, 100)
	var dead = _create_dummy_entity("Dead", 100, 0) # High initiative but dead

	turn_manager.register_entity(alive)
	turn_manager.register_entity(dead)

	turn_manager.start_combat()
	assert_eq(turn_manager.current_entity, alive, "Dead entities must be ignored")
	assert_false(turn_manager.current_round_queue.has(dead), "Dead entity should not be in queue")

## Test wait mechanic (delay_turn)
func test_delay_turn() -> void:
	var entity_a = _create_dummy_entity("Fast_A", 90)
	var entity_b = _create_dummy_entity("Fast_B", 80)
	var entity_c = _create_dummy_entity("Slow_C", 10)

	turn_manager.register_entity(entity_a)
	turn_manager.register_entity(entity_b)
	turn_manager.register_entity(entity_c)

	turn_manager.start_combat()
	# Round queue initially should be [Fast_A, Fast_B, Slow_C]
	assert_eq(turn_manager.current_entity, entity_a)

	# Fast_A delays turn.
	# Fast_A turn ends, moved to waiting_queue. Fast_B starts turn.
	turn_manager.delay_turn(entity_a)
	assert_eq(turn_manager.current_entity, entity_b, "Turn should transition to Fast_B")
	assert_true(turn_manager.waiting_queue.has(entity_a), "Fast_A should be in waiting queue")

	# Fast_B ends turn normally. Slow_C starts turn.
	turn_manager.end_turn()
	assert_eq(turn_manager.current_entity, entity_c)

	# Slow_C ends turn normally.
	# Now current_round_queue is empty. waiting_queue [Fast_A] is promoted to current_round_queue.
	# Fast_A starts its delayed turn.
	turn_manager.end_turn()
	assert_eq(turn_manager.current_entity, entity_a, "Fast_A should act at the end of the round")

	# Fast_A ends turn normally. Round ends, moves to round 2.
	watch_signals(turn_manager)
	turn_manager.end_turn()
	assert_signal_emitted(turn_manager, "round_started")
	assert_eq(turn_manager.round_number, 2, "Should increment round number")
