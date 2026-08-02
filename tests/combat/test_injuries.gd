extends "res://addons/gut/test.gd"

const CombatStatsClass = preload("res://scripts/combat/components/CombatStats.gd")
const InjuryManagerClass = preload("res://scripts/combat/components/InjuryManager.gd")
const InjuryDataClass = preload("res://resources/combat/InjuryData.gd")

var entity: Node
var stats: Node
var injury_manager: Node

# Mock injury resources
var light_injury_a: Resource
var heavy_injury_b: Resource

func before_each() -> void:
	entity = Node.new()
	entity.name = "TestWarrior"

	stats = CombatStatsClass.new()
	stats.name = "CombatStats"
	stats.max_hp = 100
	stats.current_hp = 100
	stats.max_fatigue = 100
	stats.current_fatigue = 20
	stats.initiative = 80
	entity.add_child(stats)

	injury_manager = InjuryManagerClass.new()
	injury_manager.name = "InjuryManager"
	entity.add_child(injury_manager)

	add_child(entity)

	# Manually capture base stats
	stats.capture_base_stats()

	# Create mock InjuryData instances
	light_injury_a = InjuryDataClass.new()
	light_injury_a.injury_name = "Bruised Shoulder"
	light_injury_a.stat_penalties = {"max_fatigue": 0.8}

	heavy_injury_b = InjuryDataClass.new()
	heavy_injury_b.injury_name = "Fractured Ribs"
	heavy_injury_b.stat_penalties = {"max_fatigue": 0.9, "max_hp": 0.5}

	# Inject mock injuries safely as Resource type
	var injuries_list: Array[Resource] = [light_injury_a, heavy_injury_b]
	injury_manager.available_injuries = injuries_list

func after_each() -> void:
	entity.queue_free()

## Test that injuries are NOT triggered below LIGHT_INJURY_THRESHOLD (15%)
func test_threshold_no_injury() -> void:
	injury_manager.apply_injury(0.12) # 12% damage
	assert_eq(injury_manager.applied_injuries.size(), 0, "No injury should trigger below 15%")

## Test that injury triggers above LIGHT_INJURY_THRESHOLD (15%)
func test_threshold_injury_triggered() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 42 # Force deterministic selection

	injury_manager.apply_injury(0.20, rng) # 20% damage
	assert_eq(injury_manager.applied_injuries.size(), 1, "Injury should trigger at 20% damage")

## Test deterministic selection and multiplicative penalty stacking
func test_multiplicative_penalty_stacking() -> void:
	# Force apply both injuries manually to test stacking logic
	var injuries_list: Array[Resource] = [light_injury_a, heavy_injury_b]
	injury_manager.applied_injuries = injuries_list
	injury_manager.recalculate_stats()

	# Stacking:
	# Fatigue: base 100 * 0.8 * 0.9 = 72
	# HP: base 100 * 0.5 = 50
	assert_eq(stats.max_fatigue, 72, "Max Fatigue should stack multiplicatively (100 * 0.8 * 0.9 = 72)")
	assert_eq(stats.max_hp, 50, "Max HP should be reduced by Fractured Ribs penalty (100 * 0.5 = 50)")

## Test real-time stat clamping when max stats decrease
func test_stat_clamping_on_injury() -> void:
	# Initially current_hp is 100.
	# We apply heavy_injury_b, which reduces max_hp to 50.
	# current_hp must be clamped immediately to the new max_hp (50).
	var injuries_list: Array[Resource] = [heavy_injury_b]
	injury_manager.applied_injuries = injuries_list
	injury_manager.recalculate_stats()

	assert_eq(stats.max_hp, 50, "Max HP should be 50")
	assert_eq(stats.current_hp, 50, "Current HP must be clamped to the new Max HP (50)")
