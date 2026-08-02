extends Node

## CombatStats component containing core attributes for combat entities,
## including HP, AP, Fatigue, Initiative, and Armor.

# HP
@export var max_hp: int = 100
@export var current_hp: int = 100

# Action Points (AP)
@export var max_ap: int = 9
@export var current_ap: int = 9

# Fatigue (Stamina)
@export var max_fatigue: int = 100
@export var current_fatigue: int = 0
@export var fatigue_recovery_rate: int = 15

# Initiative
@export var initiative: int = 50

# Base stats captured on ready to allow multiplicative modifiers
var base_max_hp: int = 100
var base_max_ap: int = 9
var base_max_fatigue: int = 100
var base_initiative: int = 50

# Armor stats (Task 6)
@export var max_armor_head: int = 0
@export var current_armor_head: int = 0
@export var max_armor_body: int = 0
@export var current_armor_body: int = 0
@export var head_hit_chance: float = 0.25

# Combat skills (Task 7)
@export var melee_skill: int = 50
@export var melee_defense: int = 10

func _ready() -> void:
	capture_base_stats()

## Manually capture or recapture base stats (useful for tests or dynamic stat updates).
func capture_base_stats() -> void:
	base_max_hp = max_hp
	base_max_ap = max_ap
	base_max_fatigue = max_fatigue
	base_initiative = initiative

## Connect this stats component to the TurnManager.
func connect_to_turn_manager(turn_manager: Node) -> void:
	if turn_manager.has_signal("turn_started"):
		turn_manager.connect("turn_started", _on_turn_started)

## Callback connected to the TurnManager's turn_started signal.
func _on_turn_started(entity: Node) -> void:
	if entity == get_parent():
		recover_turn_resources()

## Resets AP to max and reduces Fatigue by recovery rate (clamped).
func recover_turn_resources() -> void:
	current_ap = max_ap
	current_fatigue = clamp(current_fatigue - fatigue_recovery_rate, 0, max_fatigue)

## Query whether the entity has enough AP and room for Fatigue to perform an action.
func can_afford_action(ap_cost: int, fatigue_cost: int) -> bool:
	if current_ap < ap_cost:
		return false
	if current_fatigue + fatigue_cost > max_fatigue:
		return false
	return true

## Consumes AP and accumulates Fatigue, clamping values to valid ranges.
func consume_resources(ap: int, fatigue: int) -> void:
	current_ap = clamp(current_ap - ap, 0, max_ap)
	current_fatigue = clamp(current_fatigue + fatigue, 0, max_fatigue)
