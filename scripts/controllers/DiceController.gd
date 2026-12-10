class_name DiceController
extends HBoxContainer
## Manages two 6-sided dice, animated roll presentation, and randomized roll results.

signal roll_completed(die1: int, die2: int)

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
		die_1.set_value(4)
	if die_2 != null:
		die_2.set_value(4)


func set_accent_color(color: Color) -> void:
	if die_1 != null:
		die_1.accent_color = color
		die_1.queue_redraw()
	if die_2 != null:
		die_2.accent_color = color
		die_2.queue_redraw()


func is_rolling() -> bool:
	return _is_rolling


func roll_dice(forced_d1: int = 0, forced_d2: int = 0) -> void:
	if _is_rolling:
		return
	_is_rolling = true

	var final_d1 := forced_d1 if forced_d1 >= 1 and forced_d1 <= 6 else _rng.randi_range(1, 6)
	var final_d2 := forced_d2 if forced_d2 >= 1 and forced_d2 <= 6 else _rng.randi_range(1, 6)

	if sound_manager != null:
		sound_manager.play_dice_roll()

	# Crisp 6-frame tumble animation with scale & rotation bounce
	var ticks := 6
	for i in range(ticks):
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
