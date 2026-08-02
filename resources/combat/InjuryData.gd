extends Resource
class_name InjuryData

## InjuryData defines a Battle Brothers-style injury with multiplicative stat penalties.

@export var injury_name: String = ""

## Map from stat name (String) to multiplier (float).
## Example: {"max_fatigue": 0.8, "initiative": 0.75}
@export var stat_penalties: Dictionary = {}
