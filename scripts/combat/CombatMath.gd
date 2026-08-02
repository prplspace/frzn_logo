extends Node

## CombatMath handles all damage, location, and hit probability calculations statelessly.

## Calculate the outcome of a single attack, returning a Dictionary with the results.
## Returns: {
##   "is_head": bool,
##   "base_damage": int,
##   "armor_damage": int,
##   "hp_damage": int,
##   "armor_before": int,
##   "armor_after": int
## }
func calculate_hit_damage(
	attacker_stats: Node,
	defender_stats: Node,
	weapon_profile: Dictionary,
	rng_instance: RandomNumberGenerator
) -> Dictionary:

	# 1. Determine hit location (Head vs Body)
	var head_chance: float = defender_stats.get("head_hit_chance") if defender_stats.get("head_hit_chance") != null else 0.25
	var is_head: bool = rng_instance.randf() <= head_chance

	# 2. Calculate base damage
	var dmg_min: int = weapon_profile.get("damage_min", 0)
	var dmg_max: int = weapon_profile.get("damage_max", 0)
	var base_damage: int = rng_instance.randi_range(dmg_min, dmg_max)

	var armor_mult: float = weapon_profile.get("armor_damage_mult", 1.0)
	var ignore_percent: float = weapon_profile.get("ignore_armor_percent", 0.0)

	# Get targeted armor
	var armor_before: int = 0
	if is_head:
		armor_before = defender_stats.current_armor_head
	else:
		armor_before = defender_stats.current_armor_body

	# 3. Calculate Armor damage
	var armor_damage: int = int(round(base_damage * armor_mult))
	var armor_after: int = max(0, armor_before - armor_damage)

	# 4. Calculate direct HP damage (reduced by 10% of remaining armor)
	var direct_hp_damage: float = base_damage * ignore_percent
	var armor_reduction: float = armor_after * 0.10
	var final_direct_hp_damage: int = int(max(0.0, round(direct_hp_damage - armor_reduction)))

	# 5. Calculate excess base damage if armor was completely destroyed
	var excess_base_damage: int = 0
	if armor_damage > armor_before:
		# Base damage needed to completely destroy the remaining armor
		var base_used_for_armor: int = int(ceil(float(armor_before) / armor_mult))
		excess_base_damage = max(0, base_damage - base_used_for_armor)

	var total_hp_damage: int = final_direct_hp_damage + excess_base_damage

	# Apply standard Battle Brothers headshot 1.5x damage critical modifier to HP damage
	if is_head:
		total_hp_damage = int(round(total_hp_damage * 1.5))

	return {
		"is_head": is_head,
		"base_damage": base_damage,
		"armor_damage": armor_damage,
		"hp_damage": total_hp_damage,
		"armor_before": armor_before,
		"armor_after": armor_after
	}

## Roll to hit based on attacker's skill and defender's defense.
## Base chance is 50 + skill - defense. Clamped to [5, 95].
## Uses seeded RNG for deterministic testing.
func roll_attack(attacker_skill: int, defender_defense: int, rng_instance: RandomNumberGenerator) -> bool:
	var hit_chance: int = 50 + attacker_skill - defender_defense
	var final_hit_chance: int = clamp(hit_chance, 5, 95)

	var roll: int = rng_instance.randi_range(1, 100)
	return roll <= final_hit_chance
