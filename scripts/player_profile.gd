extends Node

signal coins_changed(total: int)
signal wardrobe_changed

const CATALOG: CosmeticCatalog = preload("res://assets/cosmetic_catalog.tres")
const SAVE_PATH := "user://arena_slash_profile.cfg"
const STAGED_SAVE_PATH := "user://arena_slash_profile.pending"
const SAMURAI := &"samurai"
const ONMYOJI := &"onmyoji"
const ORIGINAL := &"original"
const LOCAL := &"local"
const HEROES := [SAMURAI, ONMYOJI]
const SHEET_SIZE := Vector2i(512, 512)
const BASE_SHEETS := {
	SAMURAI: "res://assets/sprites/samurai.png",
	ONMYOJI: "res://assets/sprites/onmyoji.png",
}
const MAX_PNG_BYTES := 4 * 1024 * 1024

var coins := 0
var selected_hero := SAMURAI
var _owned: Dictionary[StringName, bool] = {}
var _equipped: Dictionary[StringName, StringName] = {}
var _local_sheets: Dictionary[StringName, String] = {}
var _local_textures: Dictionary[StringName, Texture2D] = {}

func _ready() -> void:
	_load_profile()

func select_hero(hero: StringName) -> Error:
	if not HEROES.has(hero):
		return ERR_INVALID_PARAMETER
	if selected_hero == hero:
		return OK
	var result := _save(coins, hero, _owned, _equipped, _local_sheets)
	if result == OK:
		selected_hero = hero
	return result

func award_coins(amount: int) -> int:
	if amount <= 0:
		return 0
	var award := mini(amount, 9223372036854775807 - coins)
	if award == 0:
		return 0
	var total := coins + award
	if _save(total, selected_hero, _owned, _equipped, _local_sheets) != OK:
		push_warning("Arena Slash could not save the coin reward.")
		return 0
	coins = total
	coins_changed.emit(coins)
	return award

func offers_for(hero: StringName) -> Array[CosmeticOffer]:
	var listed: Array[CosmeticOffer] = []
	for offer in CATALOG.offers:
		if offer != null and _valid_offer(offer, hero) and CATALOG.find_offer(offer.id) == offer and not listed.has(offer):
			listed.append(offer)
	return listed

func owns(cosmetic_id: StringName) -> bool:
	return _owned.get(cosmetic_id, false)

func equipped_id(hero: StringName) -> StringName:
	var id: StringName = _equipped.get(hero, ORIGINAL)
	if id == ORIGINAL or _owned_sheet(hero, id) != null:
		return id
	return ORIGINAL

func base_sheet(hero: StringName) -> Texture2D:
	var path: String = BASE_SHEETS.get(hero, "")
	if not path.is_empty() and ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null

func equipped_sheet(hero: StringName) -> Texture2D:
	return _owned_sheet(hero, _equipped.get(hero, ORIGINAL))

func local_sheet(hero: StringName) -> Texture2D:
	if _local_textures.has(hero):
		return _local_textures[hero]
	var stamp: String = _local_sheets.get(hero, "")
	if stamp.is_empty():
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(_wardrobe_path(hero, stamp))) != OK:
		return null
	if image.get_size() != SHEET_SIZE:
		return null
	var sheet := ImageTexture.create_from_image(image)
	_local_textures[hero] = sheet
	return sheet

func acquire(cosmetic_id: StringName) -> Error:
	var offer := CATALOG.find_offer(cosmetic_id)
	if offer == null or not _valid_offer(offer, StringName(offer.hero)):
		return ERR_INVALID_DATA
	if offer.tender != CosmeticOffer.Tender.COINS:
		return ERR_UNAVAILABLE
	if owns(cosmetic_id):
		return ERR_ALREADY_IN_USE
	if offer.coin_price < 0 or coins < offer.coin_price:
		return ERR_INVALID_PARAMETER
	if not _sheet_matches(offer.sheet()):
		return ERR_FILE_CORRUPT
	var inventory := _owned.duplicate()
	inventory[cosmetic_id] = true
	var balance := coins - offer.coin_price
	var result := _save(balance, selected_hero, inventory, _equipped, _local_sheets)
	if result != OK:
		return result
	_owned = inventory
	coins = balance
	coins_changed.emit(coins)
	wardrobe_changed.emit()
	return OK

func equip(hero: StringName, cosmetic_id: StringName) -> Error:
	if not HEROES.has(hero):
		return ERR_INVALID_PARAMETER
	if cosmetic_id != ORIGINAL and _owned_sheet(hero, cosmetic_id) == null:
		return ERR_UNAUTHORIZED
	if _equipped.get(hero, ORIGINAL) == cosmetic_id:
		return OK
	var looks := _equipped.duplicate()
	looks[hero] = cosmetic_id
	var result := _save(coins, selected_hero, _owned, looks, _local_sheets)
	if result == OK:
		_equipped = looks
		wardrobe_changed.emit()
	return result

func import_sheet(hero: StringName, path: String) -> Error:
	if not HEROES.has(hero):
		return ERR_INVALID_PARAMETER
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		return FileAccess.get_open_error()
	var length := source.get_length()
	if length < 24 or length > MAX_PNG_BYTES:
		return ERR_INVALID_DATA
	var data := source.get_buffer(length)
	var magic := PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10])
	var header := PackedByteArray([0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 2, 0, 0, 0, 2, 0])
	if data.slice(0, 8) != magic or data.slice(8, 24) != header:
		return ERR_INVALID_DATA
	var image := Image.new()
	if image.load_png_from_buffer(data) != OK or image.get_size() != SHEET_SIZE:
		return ERR_INVALID_DATA
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	var stamp := hash.finish().hex_encode()
	var previous: String = _local_sheets.get(hero, "")
	var destination := _wardrobe_path(hero, stamp)
	var create_file := previous != stamp or not FileAccess.file_exists(destination)
	if create_file:
		var result := image.save_png(destination)
		if result != OK:
			return result
	var imported := _local_sheets.duplicate()
	imported[hero] = stamp
	var looks := _equipped.duplicate()
	looks[hero] = LOCAL
	var result := _save(coins, selected_hero, _owned, looks, imported)
	if result != OK:
		if create_file and previous != stamp:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(destination))
		return result
	_local_sheets = imported
	_equipped = looks
	_local_textures[hero] = ImageTexture.create_from_image(image)
	if not previous.is_empty() and previous != stamp:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_wardrobe_path(hero, previous)))
	wardrobe_changed.emit()
	return OK

func _owned_sheet(hero: StringName, cosmetic_id: StringName) -> Texture2D:
	if cosmetic_id == LOCAL:
		return local_sheet(hero)
	if not owns(cosmetic_id):
		return null
	var offer := CATALOG.find_offer(cosmetic_id)
	if offer != null and _valid_offer(offer, hero):
		var sheet := offer.sheet()
		if _sheet_matches(sheet):
			return sheet
	return null

func _valid_offer(offer: CosmeticOffer, hero: StringName) -> bool:
	return HEROES.has(hero) and StringName(offer.hero) == hero and offer.id not in [&"", ORIGINAL, LOCAL]

func _sheet_matches(sheet: Texture2D) -> bool:
	return sheet != null and Vector2i(sheet.get_size()) == SHEET_SIZE

func _wardrobe_path(hero: StringName, stamp: String) -> String:
	return "user://wardrobe_%s_%s.png" % [hero, stamp]

func _save(balance: int, hero: StringName, owned: Dictionary, looks: Dictionary, local: Dictionary) -> Error:
	var profile := ConfigFile.new()
	profile.set_value("wallet", "coins", balance)
	profile.set_value("wardrobe", "hero", String(hero))
	profile.set_value("wardrobe", "owned", PackedStringArray(owned.keys()))
	for hero_id in HEROES:
		profile.set_value("equipped", String(hero_id), String(looks.get(hero_id, ORIGINAL)))
		profile.set_value("custom", String(hero_id), local.get(hero_id, ""))
	var result := profile.save(STAGED_SAVE_PATH)
	if result != OK:
		return result
	return DirAccess.rename_absolute(
		ProjectSettings.globalize_path(STAGED_SAVE_PATH),
		ProjectSettings.globalize_path(SAVE_PATH)
	)

func _load_profile() -> void:
	var profile := ConfigFile.new()
	if profile.load(SAVE_PATH) != OK:
		return
	var balance: Variant = profile.get_value("wallet", "coins", 0)
	if balance is int:
		coins = maxi(0, balance)
	var saved_hero := StringName(str(profile.get_value("wardrobe", "hero", SAMURAI)))
	if HEROES.has(saved_hero):
		selected_hero = saved_hero
	var owned: Variant = profile.get_value("wardrobe", "owned", PackedStringArray())
	if owned is PackedStringArray:
		for id in owned:
			if not id.is_empty() and StringName(id) not in [ORIGINAL, LOCAL]:
				_owned[StringName(id)] = true
	for hero in HEROES:
		var stamp := str(profile.get_value("custom", String(hero), ""))
		if stamp.length() == 64 and stamp.is_valid_hex_number():
			_local_sheets[hero] = stamp
		var cosmetic_id := StringName(str(profile.get_value("equipped", String(hero), ORIGINAL)))
		if cosmetic_id == ORIGINAL or cosmetic_id == LOCAL or owns(cosmetic_id):
			_equipped[hero] = cosmetic_id
