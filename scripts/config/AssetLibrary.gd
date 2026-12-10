class_name AssetLibrary
extends RefCounted
## Centralized loader for Kenney Board Game Icons in res://Asserts/kenney_board-game-icons/.

const BASE_PATH := "res://Asserts/kenney_board-game-icons/PNG/Double (128px)/"

static var _cache: Dictionary = {}


static func get_icon(filename: String) -> Texture2D:
	if _cache.has(filename):
		return _cache[filename] as Texture2D
	var full_path := BASE_PATH + filename
	if ResourceLoader.exists(full_path):
		var tex := load(full_path) as Texture2D
		if tex != null:
			_cache[filename] = tex
			return tex
	return null


static func get_dice_texture(value: int) -> Texture2D:
	var clamped := clampi(value, 1, 6)
	return get_icon("dice_%d.png" % clamped)


static func get_single_coin_icon() -> Texture2D:
	return get_icon("pawn.png")


static func get_paired_coin_icon() -> Texture2D:
	return get_icon("pawns.png")


static func get_crown_icon() -> Texture2D:
	return get_icon("crown_a.png")


static func get_shield_icon() -> Texture2D:
	return get_icon("shield.png")


static func get_sword_icon() -> Texture2D:
	return get_icon("sword.png")


static func get_rules_icon() -> Texture2D:
	return get_icon("book_open.png")


static func get_lock_icon() -> Texture2D:
	return get_icon("lock_closed.png")


static func get_unlock_icon() -> Texture2D:
	return get_icon("lock_open.png")


static func clear_cache() -> void:
	_cache.clear()
