extends Node

## InjuryManager handles tracking and applying threshold-based injuries to an entity.

const LIGHT_INJURY_THRESHOLD: float = 0.15
const HEAVY_INJURY_THRESHOLD: float = 0.33

@export var available_injuries: Array[Resource] = []

var applied_injuries: Array[Resource] = []

## Apply an injury check based on the percentage of max HP lost in a single hit.
## Expects damage_percent as a fraction (e.g., 0.25 for 25%).
func apply_injury(damage_percent: float, rng_instance: RandomNumberGenerator = null) -> void:
	if available_injuries.is_empty():
		return

	# Check if the damage meets the light injury threshold (15%)
	if damage_percent > LIGHT_INJURY_THRESHOLD:
		var selected_injury: Resource = null
		if rng_instance != null:
			var idx: int = rng_instance.randi_range(0, available_injuries.size() - 1)
			selected_injury = available_injuries[idx]
		else:
			selected_injury = available_injuries[randi() % available_injuries.size()]

		if selected_injury != null:
			applied_injuries.append(selected_injury)
			recalculate_stats()

## Recalculate parent CombatStats by applying all applied injury penalties multiplicatively.
func recalculate_stats() -> void:
	if not get_parent().has_node("CombatStats"):
		return

	var stats = get_parent().get_node("CombatStats")

	# Compute cumulative multipliers multiplicatively
	var hp_mult: float = 1.0
	var fatigue_mult: float = 1.0
	var initiative_mult: float = 1.0
	var ap_mult: float = 1.0

	for injury in applied_injuries:
		var stat_penalties = injury.get("stat_penalties")
		if stat_penalties == null:
			continue

		if stat_penalties.has("max_hp"):
			hp_mult *= stat_penalties["max_hp"]
		if stat_penalties.has("max_fatigue"):
			fatigue_mult *= stat_penalties["max_fatigue"]
		if stat_penalties.has("initiative"):
			initiative_mult *= stat_penalties["initiative"]
		if stat_penalties.has("max_ap"):
			ap_mult *= stat_penalties["max_ap"]

	# Update stats based on captured base stats
	stats.max_hp = int(stats.base_max_hp * hp_mult)
	stats.max_fatigue = int(stats.base_max_fatigue * fatigue_mult)
	stats.initiative = int(stats.base_initiative * initiative_mult)
	stats.max_ap = int(stats.base_max_ap * ap_mult)

	# Clamp current stats to new maximums
	stats.current_hp = clamp(stats.current_hp, 0, stats.max_hp)
	stats.current_fatigue = clamp(stats.current_fatigue, 0, stats.max_fatigue)
	stats.current_ap = clamp(stats.current_ap, 0, stats.max_ap)
