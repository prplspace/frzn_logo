extends Node

## TurnManager handles the flow of turn-based combat rounds,
## initiative queues, the "Wait" mechanic, and the state machine.

# Signals
signal state_changed(old_state: String, new_state: String)
signal turn_started(entity: Node)
signal turn_ended(entity: Node)
signal round_started(round_number: int)

# State constants
const ROUND_START = "ROUND_START"
const TURN_START = "TURN_START"
const WAITING_FOR_INPUT = "WAITING_FOR_INPUT"
const EXECUTING_ACTION = "EXECUTING_ACTION"
const TURN_END = "TURN_END"
const ROUND_END = "ROUND_END"

# State variables
var current_state: String = ROUND_START
var round_number: int = 0
var current_entity: Node = null

# Queues
var registered_entities: Array[Node] = []
var current_round_queue: Array[Node] = []
var waiting_queue: Array[Node] = []

# Tracks entities that have already waited this round to prevent multiple waits
var has_waited_this_round: Dictionary = {}

func register_entity(entity: Node) -> void:
	if not registered_entities.has(entity):
		registered_entities.append(entity)

func unregister_entity(entity: Node) -> void:
	registered_entities.erase(entity)
	current_round_queue.erase(entity)
	waiting_queue.erase(entity)

func start_combat() -> void:
	round_number = 1
	transition_to(ROUND_START)

func transition_to(new_state: String) -> void:
	var old_state = current_state
	current_state = new_state
	emit_signal("state_changed", old_state, new_state)

	match current_state:
		ROUND_START:
			_enter_round_start()
		TURN_START:
			_enter_turn_start()
		WAITING_FOR_INPUT:
			pass
		EXECUTING_ACTION:
			pass
		TURN_END:
			_enter_turn_end()
		ROUND_END:
			_enter_round_end()

func _enter_round_start() -> void:
	emit_signal("round_started", round_number)
	has_waited_this_round.clear()
	waiting_queue.clear()

	var active = _get_active_combatants()
	current_round_queue = _sort_by_initiative(active)

	transition_to(TURN_START)

func _enter_turn_start() -> void:
	# If current round queue is empty but there are waiting entities, promote them.
	if current_round_queue.is_empty() and not waiting_queue.is_empty():
		current_round_queue = _sort_by_initiative(waiting_queue)
		waiting_queue.clear()

	# If everything is empty, round ends.
	if current_round_queue.is_empty():
		transition_to(ROUND_END)
		return

	current_entity = current_round_queue[0]
	emit_signal("turn_started", current_entity)
	transition_to(WAITING_FOR_INPUT)

func _enter_turn_end() -> void:
	if current_entity != null:
		current_round_queue.erase(current_entity)
		emit_signal("turn_ended", current_entity)
		current_entity = null
	transition_to(TURN_START)

func _enter_round_end() -> void:
	round_number += 1
	transition_to(ROUND_START)

## End the current active entity's turn normally.
func end_turn() -> void:
	if current_state == WAITING_FOR_INPUT or current_state == EXECUTING_ACTION:
		transition_to(TURN_END)

## Move the active entity to the very end of the current Round's queue
## (re-sorted among other waiting entities by initiative).
func delay_turn(entity: Node) -> void:
	if entity != current_entity:
		return # Only the active entity can delay its turn
	if has_waited_this_round.get(entity, false):
		return # Cannot wait twice in the same round

	has_waited_this_round[entity] = true
	current_round_queue.erase(entity)
	waiting_queue.append(entity)

	emit_signal("turn_ended", entity)
	current_entity = null
	transition_to(TURN_START)

# Helper: Get all registered entities that are conscious (HP > 0)
func _get_active_combatants() -> Array[Node]:
	var active: Array[Node] = []
	for entity in registered_entities:
		if is_instance_valid(entity) and entity.has_node("CombatStats"):
			var stats = entity.get_node("CombatStats")
			if stats.get("current_hp") > 0:
				active.append(entity)
	return active

# Helper: Sort nodes by initiative stat in descending order
func _sort_by_initiative(entities: Array[Node]) -> Array[Node]:
	var sorted: Array[Node] = entities.duplicate()
	sorted.sort_custom(func(a: Node, b: Node) -> bool:
		var init_a: int = int(a.get_node("CombatStats").initiative)
		var init_b: int = int(b.get_node("CombatStats").initiative)
		return init_a > init_b
	)
	return sorted
