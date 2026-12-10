class_name GameRulesConfig
extends Resource
## Configurable rule parameters for AshtaArena.
## Allows rule variations (entry totals, capture bonuses, etc.) without changing engine code.

@export var tokens_per_player: int = 4
@export var dice_count: int = 2
@export var dice_sides: int = 6
@export var entry_totals: Array[int] = [4, 8]
@export var doubles_grant_bonus_roll: bool = false
@export var capture_grants_bonus_roll: bool = true
@export var safe_squares_grant_bonus_roll: bool = false
@export var require_exact_home_roll: bool = true
@export var bonus_roll_on_home: bool = false
@export var allow_own_token_stacking: bool = true


func is_entry_roll(total: int) -> bool:
	return entry_totals.has(total)


func duplicate_config() -> GameRulesConfig:
	var copy := GameRulesConfig.new()
	copy.tokens_per_player = tokens_per_player
	copy.dice_count = dice_count
	copy.dice_sides = dice_sides
	copy.entry_totals = entry_totals.duplicate()
	copy.doubles_grant_bonus_roll = doubles_grant_bonus_roll
	copy.capture_grants_bonus_roll = capture_grants_bonus_roll
	copy.safe_squares_grant_bonus_roll = safe_squares_grant_bonus_roll
	copy.require_exact_home_roll = require_exact_home_roll
	copy.bonus_roll_on_home = bonus_roll_on_home
	copy.allow_own_token_stacking = allow_own_token_stacking
	return copy
