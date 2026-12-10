class_name PlayerConfig
extends Resource
## Setup descriptor for a player slot in a match (supports Local Human & AI, extensible to Network).

enum ControlType {
	HUMAN_LOCAL,
	AI,
	REMOTE_NETWORK, # Reserved for future online rooms / matchmaking
}

enum AIDifficulty {
	EASY,
	MEDIUM,
	HARD,
}

@export var player_id: int = 0
@export var seat_index: int = 0
@export var display_name: String = "Player 1"
@export var color: Color = Color("#C83E37")
@export var accent_color: Color = Color("#F5D0CD")
@export var control_type: ControlType = ControlType.HUMAN_LOCAL
@export var ai_difficulty: AIDifficulty = AIDifficulty.MEDIUM


static func create_default_roster(player_count: int, board: BoardDefinition) -> Array[PlayerConfig]:
	var seats := BoardDefinition.get_active_seats_for_player_count(player_count)
	var roster: Array[PlayerConfig] = []
	for i in range(seats.size()):
		var seat := seats[i]
		var cfg := PlayerConfig.new()
		cfg.player_id = i
		cfg.seat_index = seat
		var seat_label: String = str(board.seat_names.get(seat, "Player %d" % (i + 1)))
		cfg.display_name = "%s (%s)" % [seat_label, "P%d" % (i + 1)]
		cfg.color = board.seat_colors.get(seat, Color.WHITE)
		cfg.accent_color = board.seat_accent_colors.get(seat, Color.WHITE)
		cfg.control_type = ControlType.HUMAN_LOCAL
		cfg.ai_difficulty = AIDifficulty.MEDIUM
		roster.append(cfg)
	return roster
