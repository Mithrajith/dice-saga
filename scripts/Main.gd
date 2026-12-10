class_name Main
extends Control
## Root application node managing shared configuration, audio, and transitions between MainMenu and GameScene.

var board_def: BoardDefinition
var rules_cfg: GameRulesConfig
var sound_manager: SoundManager
var main_menu: MainMenu
var game_scene: GameScene
var rules_dialog: RulesDialog
var settings_dialog: SettingsDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_def = BoardDefinition.create_default_prototype()
	rules_cfg = GameRulesConfig.new()

	sound_manager = SoundManager.new()
	add_child(sound_manager)

	main_menu = MainMenu.new()
	add_child(main_menu)
	main_menu.initialize(board_def)
	main_menu.play_requested.connect(_on_play_requested)
	main_menu.rules_requested.connect(_on_rules_requested)
	main_menu.settings_requested.connect(_on_settings_requested)
	main_menu.exit_requested.connect(func(): get_tree().quit())

	game_scene = GameScene.new()
	game_scene.visible = false
	add_child(game_scene)
	game_scene.setup(board_def, rules_cfg, sound_manager)
	game_scene.return_to_menu_requested.connect(_on_return_to_menu)
	game_scene.open_rules_requested.connect(_on_rules_requested)
	game_scene.open_settings_requested.connect(_on_settings_requested)

	rules_dialog = RulesDialog.new()
	add_child(rules_dialog)

	settings_dialog = SettingsDialog.new()
	add_child(settings_dialog)
	settings_dialog.settings_saved.connect(_on_settings_saved)


func _on_play_requested(configs: Array[PlayerConfig]) -> void:
	sound_manager.play_ui_click()
	main_menu.visible = false
	game_scene.visible = true
	game_scene.start_match(configs, rules_cfg)


func _on_return_to_menu() -> void:
	sound_manager.play_ui_click()
	game_scene.visible = false
	main_menu.visible = true


func _on_rules_requested() -> void:
	sound_manager.play_ui_click()
	rules_dialog.visible = true


func _on_settings_requested() -> void:
	sound_manager.play_ui_click()
	settings_dialog.open_with(rules_cfg, sound_manager.muted)


func _on_settings_saved(updated_rules: GameRulesConfig, muted: bool) -> void:
	rules_cfg = updated_rules
	sound_manager.set_muted(muted)
	sound_manager.play_ui_click()
	game_scene.apply_updated_rules(rules_cfg)
