class_name TokenController
extends Control
## Spawns, positions, highlights, and animates BoardToken visuals for all players.
## Handles paired coin visual state, shared-cell offsets, and hop-by-hop movement tweens.

signal token_selected(token_id: String)
signal token_hovered(token_id: String, is_hovering: bool)
signal move_animation_completed()

var board_controller: BoardController
var board_def: BoardDefinition
var token_scene: PackedScene
var sound_manager: SoundManager

var _token_nodes: Dictionary = {}
var _token_states: Dictionary = {}
var _all_players: Array[PlayerData] = []
var _is_animating: bool = false


func setup(
		p_board_controller: BoardController,
		p_token_scene: PackedScene,
		p_sound_manager: SoundManager = null
) -> void:
	board_controller = p_board_controller
	token_scene = p_token_scene
	sound_manager = p_sound_manager


func initialize_tokens(players: Array[PlayerData], p_board_def: BoardDefinition) -> void:
	_clear_tokens()
	_all_players = players
	board_def = p_board_def
	_is_animating = false

	for player in players:
		for t in player.tokens:
			var node: BoardToken
			if token_scene != null:
				node = token_scene.instantiate() as BoardToken
			else:
				node = BoardToken.new()
				node.custom_minimum_size = Vector2(36, 36)
				node.size = Vector2(36, 36)

			node.configure(t.token_id, t.token_index + 1, player.color, player.accent_color)
			node.set_paired(t.is_paired())
			node.clicked.connect(_on_token_clicked)
			node.hovered.connect(_on_token_hovered)
			add_child(node)
			_token_nodes[t.token_id] = node
			_token_states[t.token_id] = t

	sync_all_token_positions(false)


func set_selectable_moves(moves: Array[RuleEngine.MoveOption]) -> void:
	var selectable_ids: Dictionary = {}
	for m in moves:
		if m.token != null:
			selectable_ids[m.token.token_id] = true
		if m.partner_token != null and m.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR:
			selectable_ids[m.partner_token.token_id] = true

	for tid in _token_nodes.keys():
		var node: BoardToken = _token_nodes[tid]
		var can_select := selectable_ids.has(tid)
		node.set_selectable(can_select)
		if can_select:
			node.move_to_front()


func clear_selectable() -> void:
	for tid in _token_nodes.keys():
		var node: BoardToken = _token_nodes[tid]
		node.set_selectable(false)


func animate_move_result(result: RuleEngine.MoveResult) -> void:
	if result == null or result.move == null or result.move.token == null:
		move_animation_completed.emit()
		return

	clear_selectable()
	_is_animating = true

	var token := result.move.token
	var node: BoardToken = _token_nodes.get(token.token_id, null)
	var partner_node: BoardToken = null
	if result.move.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR and result.move.partner_token != null:
		partner_node = _token_nodes.get(result.move.partner_token.token_id, null)

	if node == null or board_controller == null:
		sync_all_token_positions(false)
		_is_animating = false
		move_animation_completed.emit()
		return

	node.move_to_front()
	if partner_node != null:
		partner_node.move_to_front()

	var step_coords := result.move.step_coords
	if result.move.move_type == RuleEngine.MoveOption.MoveType.ENTER and sound_manager != null:
		sound_manager.play_token_enter()

	var token_size := _compute_token_size(token.is_home(), false)
	for i in range(step_coords.size()):
		var coord := step_coords[i]
		var dest_center := board_controller.grid_to_local_center(coord)
		var target_pos := dest_center - token_size * 0.5
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(node, "position", target_pos, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(node, "size", token_size, 0.13)
		if partner_node != null:
			tween.tween_property(partner_node, "position", target_pos + Vector2(3, -3), 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tween.tween_property(partner_node, "size", token_size, 0.13)
		var hop_tween := create_tween()
		hop_tween.tween_property(node, "scale", Vector2(1.16, 1.16), 0.065)
		hop_tween.tween_property(node, "scale", Vector2.ONE, 0.065)
		await tween.finished
		if sound_manager != null and result.move.move_type != RuleEngine.MoveOption.MoveType.ENTER:
			sound_manager.play_token_step()

	if not result.captured_tokens.is_empty():
		if sound_manager != null:
			sound_manager.play_capture()
		var cap_tweens: Array[Tween] = []
		for cap in result.captured_tokens:
			var cap_node: BoardToken = _token_nodes.get(cap.token_id, null)
			if cap_node != null:
				cap_node.set_paired(false)
				var base_center := board_controller.get_base_slot_local_center(cap.seat_index, cap.token_index)
				var base_size := _compute_token_size(false, true)
				var base_pos := base_center - base_size * 0.5
				var tw := create_tween()
				tw.set_parallel(true)
				tw.tween_property(cap_node, "position", base_pos, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(cap_node, "size", base_size, 0.26)
				cap_tweens.append(tw)
		for tw in cap_tweens:
			if tw.is_running():
				await tw.finished

	if result.move.reaches_home and sound_manager != null:
		sound_manager.play_home_reached()

	sync_all_token_positions(true)
	_is_animating = false
	move_animation_completed.emit()


func sync_all_token_positions(smooth: bool = false) -> void:
	if board_controller == null or board_def == null:
		return

	var groups: Dictionary = {}
	for player in _all_players:
		for t in player.tokens:
			var n: BoardToken = _token_nodes.get(t.token_id, null)
			if n != null:
				n.set_paired(t.is_paired())

			if t.is_in_base():
				if n == null:
					continue
				var base_center := board_controller.get_base_slot_local_center(t.seat_index, t.token_index)
				var base_size := _compute_token_size(false, true)
				_place_token_node(n, base_center - base_size * 0.5, base_size, smooth)
			else:
				var coord := t.get_board_coord(board_def)
				if not groups.has(coord):
					groups[coord] = []
				groups[coord].append(t)

	var cell_size := board_controller.get_cell_size()
	for coord in groups.keys():
		var list: Array = groups[coord]
		var center := board_controller.grid_to_local_center(coord)
		var count := list.size()
		var is_home_cell: bool = (coord == board_def.home_destination)

		for idx in range(count):
			var t: TokenState = list[idx]
			var node: BoardToken = _token_nodes.get(t.token_id, null)
			if node == null:
				continue
			var token_size := _compute_token_size(is_home_cell or count > 1, false)
			var offset := _compute_stack_offset(idx, count, cell_size, is_home_cell)
			var target_pos := center + offset - token_size * 0.5
			_place_token_node(node, target_pos, token_size, smooth)


func _place_token_node(node: BoardToken, target_pos: Vector2, token_size: Vector2, smooth: bool) -> void:
	if smooth:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(node, "position", target_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(node, "size", token_size, 0.14)
	else:
		node.size = token_size
		node.position = target_pos


func _compute_token_size(compact: bool, is_base_slot: bool) -> Vector2:
	var cs := board_controller.get_cell_size() if board_controller != null else 64.0
	var ratio := 0.33 if is_base_slot else (0.40 if compact else 0.56)
	var px := clampf(cs * ratio, 14.0, 46.0)
	return Vector2(px, px)


func _compute_stack_offset(idx: int, count: int, cell_size: float, is_home_cell: bool) -> Vector2:
	if count <= 1 and not is_home_cell:
		return Vector2.ZERO
	if is_home_cell:
		var spread := cell_size * 0.24
		var angle := (float(idx) / float(maxi(1, count))) * TAU - PI * 0.25
		return Vector2(cos(angle), sin(angle)) * spread
	var r := cell_size * 0.18
	var ang := (float(idx) / float(count)) * TAU - PI * 0.25
	return Vector2(cos(ang), sin(ang)) * r


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not _is_animating:
		sync_all_token_positions(false)


func _on_token_clicked(token_id: String) -> void:
	token_selected.emit(token_id)


func _on_token_hovered(token_id: String, is_hovering: bool) -> void:
	token_hovered.emit(token_id, is_hovering)


func _clear_tokens() -> void:
	for tid in _token_nodes.keys():
		var node: Node = _token_nodes[tid]
		if is_instance_valid(node):
			node.queue_free()
	_token_nodes.clear()
	_token_states.clear()
