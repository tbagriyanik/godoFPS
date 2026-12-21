class_name CityServices
extends RefCounted

## Şehir içi hizmetler: kafe yemeği, otobüsle ulaşım ve NPC mesleklerine bağlı görevler.

const CAFE_MEAL_COST := 15
const BUS_FARE := 10

const PROFESSION_QUESTS := {
	"Doktor": {"id": "doc_medkit", "title_tr": "İlaç Teslimatı", "title_en": "Medicine Delivery", "reward": 45, "trust": 20.0},
	"Doctor": {"id": "doc_medkit", "title_tr": "İlaç Teslimatı", "title_en": "Medicine Delivery", "reward": 45, "trust": 20.0},
	"Öğretmen": {"id": "teacher_books", "title_tr": "Kitap Yardımı", "title_en": "Book Help", "reward": 30, "trust": 15.0},
	"Teacher": {"id": "teacher_books", "title_tr": "Kitap Yardımı", "title_en": "Book Help", "reward": 30, "trust": 15.0},
	"Mühendis": {"id": "eng_parts", "title_tr": "Yedek Parça Bul", "title_en": "Find Spare Parts", "reward": 50, "trust": 18.0},
	"Engineer": {"id": "eng_parts", "title_tr": "Yedek Parça Bul", "title_en": "Find Spare Parts", "reward": 50, "trust": 18.0},
	"Esnaf": {"id": "shop_stock", "title_tr": "Market Stoğu", "title_en": "Market Stock", "reward": 35, "trust": 15.0},
	"Merchant": {"id": "shop_stock", "title_tr": "Market Stoğu", "title_en": "Market Stock", "reward": 35, "trust": 15.0},
	"Fırıncı": {"id": "baker_flour", "title_tr": "Un Çuvalı Taşı", "title_en": "Deliver Flour", "reward": 25, "trust": 14.0},
	"Baker": {"id": "baker_flour", "title_tr": "Un Çuvalı Taşı", "title_en": "Deliver Flour", "reward": 25, "trust": 14.0},
}

static func eat_at_cafe(player: Node) -> bool:
	if player == null:
		return false
	var money: int = int(player.get("money"))
	if money < CAFE_MEAL_COST:
		if player.has_method("_show_toast"):
			var en := LanguageManager.lang == "en"
			player.call("_show_toast", "Not enough money for a meal (%d)." % CAFE_MEAL_COST if en else "Yemek için yeterli paran yok (%d)." % CAFE_MEAL_COST)
		return false
	player.set("money", money - CAFE_MEAL_COST)
	if "hunger" in player:
		player.set("hunger", 100.0)
	if "thirst" in player:
		player.set("thirst", 100.0)
	if "health" in player:
		player.set("health", minf(float(player.get("health")) + 10.0, 100.0))
	if player.has_method("_show_toast"):
		var en := LanguageManager.lang == "en"
		player.call("_show_toast", "Meal served! (-%d)" % CAFE_MEAL_COST if en else "Afiyet olsun! (-%d)" % CAFE_MEAL_COST)
	return true

static func take_bus(player: Node3D, destination: Vector3, fare: int = BUS_FARE) -> bool:
	if player == null:
		return false
	var money: int = int(player.get("money"))
	if money < fare:
		if player.has_method("_show_toast"):
			var en := LanguageManager.lang == "en"
			player.call("_show_toast", "Not enough money for the bus (%d)." % fare if en else "Otobüs bileti için yeterli paran yok (%d)." % fare)
		return false
	player.set("money", money - fare)
	player.global_position = destination + Vector3(0.0, 0.5, 0.0)
	if player.has_method("_show_toast"):
		var en := LanguageManager.lang == "en"
		player.call("_show_toast", "Arrived by bus (-%d)." % fare if en else "Otobüsle ulaşıldı (-%d)." % fare)
	return true

static func get_profession_quest(profession: String) -> Dictionary:
	if PROFESSION_QUESTS.has(profession):
		return (PROFESSION_QUESTS[profession] as Dictionary).duplicate()
	return {
		"id": "city_errand",
		"title_tr": "Şehir Yardımı",
		"title_en": "City Errand",
		"reward": 20,
		"trust": 12.0,
	}
