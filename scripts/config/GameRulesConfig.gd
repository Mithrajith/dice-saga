class_name GameRulesConfig
extends Resource
## Configurable rule parameters for AshtaArena with independent two-dice movement,
## kill-to-enter-inner-ring gate, and inner-X pairing ("jodi") mechanics.

enum EntryRuleMode {
	SPECIFIC_VALUES, ## Enter only when an individual die matches entry_die_values (default [1, 6])
	FREE_ENTRY,      ## Any individual die value (1..6) can enter a coin onto the starting square
}

@export var tokens_per_player: int = 6
@export var dice_count: int = 2
@export var dice_sides: int = 6

## Token entry from START onto outer ring
@export var entry_rule_mode: EntryRuleMode = EntryRuleMode.SPECIFIC_VALUES
@export var entry_die_values: Array[int] = [1, 6]
@export var entry_rule_confirmed: bool = true

## Inner 5x5 ring gate & pairing rules
@export var require_kill_for_inner_ring: bool = true
@export var allow_outer_lineup_win: bool = true
@export var allow_own_stacking_outside_inner_x: bool = false
@export var enable_pairing_mechanic: bool = true
@export var allow_combined_dice_for_pairs: bool = true

## Independent two-dice turn rules
@export var skip_unusable_die_and_continue: bool = true
@export var allow_choosing_die_order: bool = true

## Combat, safe-zone, and home rules
@export var doubles_grant_bonus_roll: bool = false
@export var capture_grants_bonus_roll: bool = true
@export var safe_squares_grant_bonus_roll: bool = false
@export var require_exact_home_roll: bool = true
@export var bonus_roll_on_home: bool = false


func is_entry_die_value(die_value: int) -> bool:
	if die_value < 1 or die_value > dice_sides:
		return false
	match entry_rule_mode:
		EntryRuleMode.FREE_ENTRY:
			return true
		EntryRuleMode.SPECIFIC_VALUES:
			return entry_die_values.has(die_value)
	return false


func get_entry_rule_label() -> String:
	if entry_rule_mode == EntryRuleMode.FREE_ENTRY:
		return "Any Die (1-6)"
	var parts: Array[String] = []
	for v in entry_die_values:
		parts.append(str(v))
	return "Die %s" % " or ".join(parts)


func duplicate_config() -> GameRulesConfig:
	var copy := GameRulesConfig.new()
	copy.tokens_per_player = tokens_per_player
	copy.dice_count = dice_count
	copy.dice_sides = dice_sides
	copy.entry_rule_mode = entry_rule_mode
	copy.entry_die_values = entry_die_values.duplicate()
	copy.entry_rule_confirmed = entry_rule_confirmed
	copy.require_kill_for_inner_ring = require_kill_for_inner_ring
	copy.allow_outer_lineup_win = allow_outer_lineup_win
	copy.allow_own_stacking_outside_inner_x = allow_own_stacking_outside_inner_x
	copy.enable_pairing_mechanic = enable_pairing_mechanic
	copy.allow_combined_dice_for_pairs = allow_combined_dice_for_pairs
	copy.skip_unusable_die_and_continue = skip_unusable_die_and_continue
	copy.allow_choosing_die_order = allow_choosing_die_order
	copy.doubles_grant_bonus_roll = doubles_grant_bonus_roll
	copy.capture_grants_bonus_roll = capture_grants_bonus_roll
	copy.safe_squares_grant_bonus_roll = safe_squares_grant_bonus_roll
	copy.require_exact_home_roll = require_exact_home_roll
	copy.bonus_roll_on_home = bonus_roll_on_home
	return copy
