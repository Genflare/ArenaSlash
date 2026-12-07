class_name CosmeticCatalog
extends Resource

@export var offers: Array[CosmeticOffer] = []

func find_offer(id: StringName) -> CosmeticOffer:
	for offer in offers:
		if offer != null and offer.id == id:
			return offer
	return null
