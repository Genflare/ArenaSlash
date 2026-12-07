class_name CosmeticOffer
extends Resource

enum Tender { COINS, FUTURE_REAL_MONEY }

@export var id: StringName
@export var title := ""
@export_enum("samurai", "onmyoji") var hero := "samurai"
@export_file("*.png") var sheet_path := ""
@export var tender: Tender = Tender.COINS
@export_range(0, 100000, 1, "or_greater") var coin_price := 0
## A future storefront would resolve this identifier and return a verified entitlement.
@export var product_id := ""

func sheet() -> Texture2D:
	if sheet_path.begins_with("res://") and ResourceLoader.exists(sheet_path, "Texture2D"):
		return load(sheet_path) as Texture2D
	return null
