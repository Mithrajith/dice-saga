class_name DiceController
extends HBoxContainer
## Manages two independent 6-sided dice, animated roll presentation, and die selection state.

signal roll_completed(die1: int, die2: int)
signal die_selected(die_index: int)

@export var die_1_path: NodePath
@export var die_2_path: NodePath

var die_1: DiceFace
var die_2: DiceFace
var sound_manager: SoundManager
var _rng := RandomNumberGenerator.new()
var _is_rolling: bool = false


func _ready() -> void:
	_rng.randomize()
	if not die_1_path.is_empty():
		die_1 = get_node_or_null(die_1_path) as DiceFace
	if not die_2_path.is_empty():
		die_2 = get_node_or_null(die_2_path) as DiceFace


func setup(p_die_1: DiceFace, p_die_2: DiceFace, p_sound: SoundManager = null) -> void:
	die_1 = p_die_1
	die_2 = p_die_2
	sound_manager = p_sound
	if die_1 != null:
		die_1.die_index = 1
		die_1.set_value(1)
		if not die_1.die_clicked.is_connected(_on_die_clicked):
			die_1.die_clicked.connect(_on_die_clicked)
	if die_2 != null:
		die_2.die_index = 2
		die_2.set_value(6)
		if not die_2.die_clicked.is_connected(_on_die_clicked):
			die_2.die_clicked.connect(_on_die_clicked)


func set_accent_color(color: Color) -> void:
	if die_1 != null:
		die_1.accent_color = color
		die_1.queue_redraw()
	if die_2 != null:
		die_2.accent_color = color
		die_2.queue_redraw()


func sync_turn_state(dice_turn: DiceTurnController, allow_choice: bool) -> void:
	if dice_turn == null:
		return
	if dice_turn.die1_value > 0 and die_1 != null:
		die_1.set_value(dice_turn.die1_value)
	if dice_turn.die2_value > 0 and die_2 != null:
		die_2.set_value(dice_turn.die2_value)

	var d1_clickable := allow_choice and dice_turn.can_consume_die(1) and dice_turn.active_die_index != 1
	var d2_clickable := allow_choice and dice_turn.can_consume_die(2) and dice_turn.active_die_index != 2

	if die_1 != null:
		die_1.set_turn_visual_state(
			dice_turn.active_die_index == 1,
			dice_turn.die1_completed,
			dice_turn.die1_forfeited,
			d1_clickable
		)
	if die_2 != null:
		die_2.set_turn_visual_state(
			dice_turn.active_die_index == 2,
			dice_turn.die2_completed,
			dice_turn.die2_forfeited,
			d2_clickable
		)


func reset_for_new_turn() -> void:
	if die_1 != null:
		die_1.set_turn_visual_state(false, false, false, false)
	if die_2 != null:
		die_2.set_turn_visual_state(false, false, false, false)


func is_rolling() -> bool:
	return _is_rolling


func roll_dice(forced_d1: int = 0, forced_d2: int = 0) -> void:
	if _is_rolling:
		return
	_is_rolling = true
	reset_for_new_turn()

	var final_d1 := forced_d1 if forced_d1 >= 1 and forced_d1 <= 6 else _rng.randi_range(1, 6)
	var final_d2 := forced_d2 if forced_d2 >= 1 and forced_d2 <= 6 else _rng.randi_range(1, 6)

	if sound_manager != null:
		sound_manager.play_dice_roll()

	for i in range(6):
		if die_1 != null:
			die_1.set_value(_rng.randi_range(1, 6))
			die_1.rotation = _rng.randf_range(-0.16, 0.16)
			die_1.scale = Vector2(1.08, 1.08)
		if die_2 != null:
			die_2.set_value(_rng.randi_range(1, 6))
			die_2.rotation = _rng.randf_range(-0.16, 0.16)
			die_2.scale = Vector2(1.08, 1.08)
		await get_tree().create_timer(0.05).timeout

	if die_1 != null:
		die_1.set_value(final_d1)
		var tw1 := create_tween()
		tw1.set_parallel(true)
		tw1.tween_property(die_1, "rotation", 0.0, 0.10)
		tw1.tween_property(die_1, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if die_2 != null:
		die_2.set_value(final_d2)
		var tw2 := create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(die_2, "rotation", 0.0, 0.10)
		tw2.tween_property(die_2, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(0.08).timeout
	_is_rolling = false
	roll_completed.emit(final_d1, final_d2)


func _on_die_clicked(idx: int) -> void:
	die_selected.emit(idx)
