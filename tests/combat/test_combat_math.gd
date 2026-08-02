extends "res://addons/gut/test.gd"

const CombatStatsClass = preload("res://scripts/combat/components/CombatStats.gd")
const CombatMathClass = preload("res://scripts/combat/CombatMath.gd")

var combat_math: Node
var attacker: Node
var defender: Node

func before_each() -> void:
	combat_math = CombatMathClass.new()
	add_child(combat_math)

	attacker = CombatStatsClass.new()
	add_child(attacker)

	defender = CombatStatsClass.new()
	add_child(defender)

func after_each() -> void:
	attacker.queue_free()
	defender.queue_free()
	combat_math.queue_free()

## Test scenario 1: High armor-damage weapon (like a hammer) vs heavy armor.
func test_hammer_vs_heavy_armor() -> void:
	var hammer = {
		"damage_min": 50,
		"damage_max": 50,
		"armor_damage_mult": 2.0,
		"ignore_armor_percent": 0.1
	}

	defender.current_armor_body = 200
	defender.head_hit_chance = 0.25

	var rng = RandomNumberGenerator.new()
	rng.seed = 1 # BODY_SEED (randf() > 0.25)

	var result = combat_math.calculate_hit_damage(attacker, defender, hammer, rng)

	# Calculation:
	# Base damage = 50. Body hit.
	# Armor damage = 50 * 2.0 = 100.
	# Remaining armor = 200 - 100 = 100.
	# Direct HP damage = 50 * 0.10 = 5.
	# Armor reduction = 100 * 0.10 = 10.
	# HP damage = max(0, 5 - 10) = 0.
	# Excess base damage = 0.
	# Total HP damage = 0.
	assert_eq(result.is_head, false)
	assert_eq(result.armor_damage, 100, "Armor damage should be 100")
	assert_eq(result.armor_after, 100, "Remaining armor should be 100")
	assert_eq(result.hp_damage, 0, "No HP damage should penetrate heavy armor")

## Test scenario 2: High direct-damage weapon (like a dagger) vs heavy armor.
func test_dagger_vs_heavy_armor() -> void:
	var dagger = {
		"damage_min": 20,
		"damage_max": 20,
		"armor_damage_mult": 0.7,
		"ignore_armor_percent": 0.5
	}

	defender.current_armor_body = 200
	defender.head_hit_chance = 0.25

	var rng = RandomNumberGenerator.new()
	rng.seed = 1 # BODY_SEED (randf() > 0.25)

	var result = combat_math.calculate_hit_damage(attacker, defender, dagger, rng)

	# Calculation:
	# Base damage = 20. Body hit.
	# Armor damage = 20 * 0.7 = 14.
	# Remaining armor = 200 - 14 = 186.
	# Direct HP damage = 20 * 0.50 = 10.
	# Armor reduction = 186 * 0.10 = 18.6 -> rounded to 19 or 19.
	# HP damage = max(0, 10 - 19) = 0.
	# Excess base damage = 0.
	assert_eq(result.armor_damage, 14, "Armor damage should be 14")
	assert_eq(result.hp_damage, 0, "HP damage should still be fully mitigated by heavy armor")

## Test scenario 3: Standard attack against an unarmored target.
func test_standard_vs_unarmored() -> void:
	var standard_weapon = {
		"damage_min": 40,
		"damage_max": 40,
		"armor_damage_mult": 1.0,
		"ignore_armor_percent": 0.2
	}

	defender.current_armor_body = 0
	defender.head_hit_chance = 0.25

	var rng = RandomNumberGenerator.new()
	rng.seed = 1 # BODY_SEED (randf() > 0.25)

	var result = combat_math.calculate_hit_damage(attacker, defender, standard_weapon, rng)

	# Calculation:
	# Base damage = 40. Body hit.
	# Armor damage = 40. Remaining armor = 0.
	# Direct HP damage = 40 * 0.20 = 8.
	# Armor reduction = 0 * 0.1 = 0. Final direct = 8.
	# Excess base damage = 40 - (0/1.0) = 40.
	# Total HP damage = 8 + 40 = 48.
	assert_eq(result.armor_after, 0)
	assert_eq(result.hp_damage, 48, "Total HP damage on unarmored target should be 48")

## Test head strike critical multiplier.
func test_head_strike_critical() -> void:
	var standard_weapon = {
		"damage_min": 40,
		"damage_max": 40,
		"armor_damage_mult": 1.0,
		"ignore_armor_percent": 0.2
	}

	defender.current_armor_head = 0
	defender.head_hit_chance = 0.25

	var rng = RandomNumberGenerator.new()
	rng.seed = 0 # HEAD_SEED (randf() <= 0.25)

	var result = combat_math.calculate_hit_damage(attacker, defender, standard_weapon, rng)

	# Calculation:
	# Base damage = 40. Head hit.
	# Armor damage = 40. Remaining head armor = 0.
	# Direct HP damage = 40 * 0.20 = 8.
	# Armor reduction = 0.
	# Excess base damage = 40.
	# Base HP damage = 48.
	# Head strike critical multiplier: 48 * 1.5 = 72.
	assert_eq(result.is_head, true)
	assert_eq(result.hp_damage, 72, "Headstrike HP damage should be multiplied by 1.5 (48 * 1.5 = 72)")

## Test roll_attack with probability calculations and clamping.
func test_roll_attack() -> void:
	var rng = RandomNumberGenerator.new()

	# Case A: High hit chance (90%)
	# Base chance: 50 + 50 (skill) - 10 (defense) = 90%.
	# Let's seed the RNG with ROLL_4_SEED (7) which rolls 4. 4 <= 90 is True (Hit).
	rng.seed = 7
	var hit_success = combat_math.roll_attack(50, 10, rng)
	assert_true(hit_success, "90% hit chance with roll of 4 should succeed")

	# Case B: Maximum clamping (capped at 95%)
	# Skill 100, Defense 10 -> Base chance is 50 + 100 - 10 = 140%.
	# Final chance must clamp to 95%.
	# Let's seed with ROLL_99_SEED (46) which rolls 99. 99 <= 95 is False (Miss).
	rng.seed = 46
	var hit_fail_clamp = combat_math.roll_attack(100, 10, rng)
	assert_false(hit_fail_clamp, "95% maximum clamped hit chance with roll of 99 should fail")

	# Case C: Minimum clamping (capped at 5%)
	# Skill 10, Defense 100 -> Base chance is 50 + 10 - 100 = -40%.
	# Final chance must clamp to 5%.
	# Let's seed with ROLL_4_SEED (7) which rolls 4. 4 <= 5 is True (Hit).
	rng.seed = 7
	var hit_success_min_clamp = combat_math.roll_attack(10, 100, rng)
	assert_true(hit_success_min_clamp, "5% minimum clamped hit chance with roll of 4 should succeed")
