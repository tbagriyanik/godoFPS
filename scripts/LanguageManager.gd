class_name LanguageManager
extends RefCounted

## Tek merkezi dil yöneticisi. Tüm UI scriptleri buradan dil ve çeviri alır.
## Static sınıf: örnek/autoload gerekmez, LanguageManager.t("key") şeklinde kullanılır.

static var lang: String = "tr" # "tr" veya "en"
static var _loaded: bool = false

# UI metinleri: anahtar -> {tr, en}
static var TEXTS: Dictionary = {
	"menu.start": {"tr": "Başla", "en": "Start"},
	"menu.resume": {"tr": "Devam Et", "en": "Resume"},
	"menu.settings": {"tr": "Ayarlar", "en": "Settings"},
	"menu.quit": {"tr": "Çıkış", "en": "Quit"},
	"menu.reset": {"tr": "Oyunu Sıfırla", "en": "Reset Game"},
	"menu.back": {"tr": "Geri", "en": "Back"},
	"menu.close": {"tr": "❌ Kapat", "en": "❌ Close"},
	"help.keys": {"tr": "Tuşlar:\nWASD: Hareket | Space: Zıpla | Esc: Menü | Tab: Envanter\nE: Etkileşim / Dron / Kamp Ateşi | Sol Tık: At / Su Püskürt\n1: Taş | 2: Ok | K: Ok Yap | F: Meyve Ye\nDron: Q/Space Yukarı, Z/C/Shift Aşağı\nAteşte [E]: Et ile iyileş | Kamp Ateşi: Et pişir", "en": "Keys:\nWASD: Move | Space: Jump | Esc: Menu | Tab: Inventory\nE: Interact / Drone / Campfire | Left Click: Shoot / Water Spray\n1: Stone | 2: Arrow | K: Craft Arrow | F: Eat Fruit\nDrone: Q/Space Up, Z/C/Shift Down\nFire [E]: Heal with Meat | Campfire: Cook Meat"},
	"setting.aa": {"tr": "Anti-Aliasing (MSAA)", "en": "Anti-Aliasing (MSAA)"},
	"setting.fog": {"tr": "Sis (Fog)", "en": "Fog"},
	"setting.shadows": {"tr": "Gölgeler", "en": "Shadows"},
	"setting.language": {"tr": "Dil", "en": "Language"},
	"lang.tr": {"tr": "Türkçe", "en": "Turkish"},
	"lang.en": {"tr": "English", "en": "English"},
	"warning.low_battery": {"tr": "Pil düşük! Şarj pad'ine dönülüyor...", "en": "Low battery! Returning to charging pad..."},
	# Player HUD
	"hud.bag": {"tr": "🎒 %d/%d  [%s | K: Ok | F: Meyve | Tab: Çanta]", "en": "🎒 %d/%d  [%s | K: Arrow | F: Fruit | Tab: Bag]"},
	"hud.interact": {"tr": "[E] Etkileşim", "en": "[E] Interact"},
	"toast.bag_full": {"tr": "Çanta dolu!", "en": "Bag full!"},
	"grab.label": {"tr": "Nesne tutuldu (sağ tık: bırak)", "en": "Object grabbed (right click: release)"},
	"gameover.title": {"tr": "Oyun Bitti", "en": "Game Over"},
	"gameover.stats": {"tr": "İstatistikler:\nGün: %d\nEt: %d | Odun: %d | Meyve: %d | Ok: %d", "en": "Stats:\nDay: %d\nMeat: %d | Wood: %d | Fruit: %d | Arrow: %d"},
	"gameover.btn": {"tr": "Yeniden Başla", "en": "Restart"},
	"cookingpot": {"tr": "Tencere", "en": "CookingPot"},
	"chargingpad": {"tr": "Şarj Padı", "en": "ChargingPad"},
	# World HUD
	"hud.fire": {"tr": "🔥 %d/%d", "en": "🔥 %d/%d"},
	"hud.day": {"tr": "📅 %d", "en": "📅 Day %d"},
	"hud.clock": {"tr": "🕐 %02d:%02d", "en": "🕐 %02d:%02d"},
	"hud.bag_short": {"tr": "🎒 0/30", "en": "🎒 0/30"},
	"hud.compass": {"tr": "Pusula: %s (%d°)", "en": "Compass: %s (%d°)"},
	"hud.drone": {"tr": "▼ Dron (%dm)", "en": "▼ Drone (%dm)"},
	"hud.mission": {"tr": "Görev: Dronu [E] ile kullan, [Sol Tık] ile su püskürtüp yangınları söndür.", "en": "Mission: Use drone with [E], spray water with [Left Click] to extinguish fires."},
	"hud.mission_done": {"tr": "Görev Tamamlandı: Tüm yangınlar söndürüldü!", "en": "Mission Complete: All fires extinguished!"},
	"hud.score": {"tr": "Skor: %d", "en": "Score: %d"},
	"hud.quest": {"tr": "Görev: %s %d/%d (+%d puan)", "en": "Quest: %s %d/%d (+%d pts)"},
	"notice.quest_fail": {"tr": "Görev tamamlanamadı: %s", "en": "Quest failed: %s"},
	"notice.quest_done": {"tr": "Görev tamamlandı: %s  +%d puan!", "en": "Quest completed: %s  +%d pts!"},
	"notice.basket": {"tr": "🏀 Basketbol! +%d puan", "en": "🏀 Basket! +%d pts"},
	"notice.sleep": {"tr": "😴 İyi uykular... Gün %d", "en": "😴 Sleep well... Day %d"},
	"chest.title": {"tr": "📦 Sandık", "en": "📦 Chest"},
	"storage.bag": {"tr": "🎒 Çantan", "en": "🎒 Your Bag"},
	"storage.chest": {"tr": "📦 Sandık", "en": "📦 Chest"},
	"storage.hint": {"tr": "Oklarla eşya taşı  •  Esc: Kapat", "en": "Use arrows to move items  •  Esc: Close"},
	"compass.n": {"tr": "K", "en": "N"},
	# Inventory
	"inv.title": {"tr": "🎒 Envanter & Üretim", "en": "🎒 Inventory & Crafting"},
	"inv.hint": {"tr": "Tab / I: Kapat  •  Kamp Ateşi: Et pişirir", "en": "Tab / I: Close  •  Campfire: Cook meat"},
	"inv.resources": {"tr": "📦 Kaynaklar", "en": "📦 Resources"},
	"inv.crafting": {"tr": "⚒️ Üretim", "en": "⚒️ Crafting"},
	"inv.food": {"tr": "🍽️ Yiyecek", "en": "🍽️ Food"},
	"inv.close": {"tr": "❌ Kapat", "en": "❌ Close"},
	"item.meat": {"tr": "Et", "en": "Meat"},
	"item.cooked": {"tr": "Pişmiş Et", "en": "Cooked Meat"},
	"item.dried": {"tr": "Kurutulmuş Et", "en": "Dried Meat"},
	"item.wood": {"tr": "Odun", "en": "Wood"},
	"item.arrow": {"tr": "Ok", "en": "Arrow"},
	"item.fruit": {"tr": "Meyve", "en": "Fruit"},
	"craft.arrows": {"tr": "🏹 Ok x3 üret  —  🪵 Odun x1", "en": "🏹 Craft 3 Arrows  —  🪵 1 Wood"},
	"craft.dried": {"tr": "🥩 Kurutulmuş Et  —  🍖 Et x2", "en": "🥩 Dried Meat  —  🍖 2 Meat"},
	"eat.meat": {"tr": "🍖 Çiğ Et ye  (+10 can)", "en": "🍖 Eat Raw Meat  (+10 HP)"},
	"eat.cooked": {"tr": "🍗 Pişmiş Et ye  (+40 can)", "en": "🍗 Eat Cooked Meat  (+40 HP)"},
	"eat.dried": {"tr": "🥩 Kurutulmuş Et ye  (+25 can)", "en": "🥩 Eat Dried Meat  (+25 HP)"},
	"eat.fruit": {"tr": "🍎 Meyve ye  (+10 can)", "en": "🍎 Eat Fruit  (+10 HP)"},
}

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK and cfg.has_section("settings"):
		lang = str(cfg.get_value("settings", "lang", "tr"))

static func set_lang(code: String) -> void:
	lang = code
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	cfg.set_value("settings", "lang", code)
	cfg.save("user://save.cfg")

static func t(key: String) -> String:
	_ensure_loaded()
	var entry: Dictionary = TEXTS.get(key, {})
	return str(entry.get(lang, entry.get("tr", key)))
