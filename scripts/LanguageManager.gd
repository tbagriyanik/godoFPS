class_name LanguageManager
extends RefCounted

## Tek merkezi dil yöneticisi. Tüm UI scriptleri buradan dil ve çeviri alır.
## Static sınıf: örnek/autoload gerekmez, LanguageManager.t("key") şeklinde kullanılır.

static var lang: String = "tr" # "tr" veya "en"
static var _loaded: bool = false

# UI metinleri: anahtar -> {tr, en}
static var TEXTS: Dictionary = {
	"menu.title": {"tr": "FPS Oyunu", "en": "FPS Game"},
	"menu.start": {"tr": "Başla", "en": "Start"},
	"menu.resume": {"tr": "Devam Et", "en": "Resume"},
	"menu.settings": {"tr": "Ayarlar", "en": "Settings"},
	"menu.quit": {"tr": "Çıkış", "en": "Quit"},
	"menu.reset": {"tr": "Oyunu Sıfırla", "en": "Reset Game"},
	"menu.back": {"tr": "Geri", "en": "Back"},
	"menu.close": {"tr": "❌ Kapat", "en": "❌ Close"},
	"help.keys": {"tr": "Tuşlar:\nWASD: Hareket | Space: Zıpla | Esc: Menü | Tab: Envanter\nE: Etkileşim / Dron / Kamp Ateşi | Sol Tık: At / Su Püskürt\n1: Taş | 2: Ok | 3: Arbalet (sağ tık: zoom) | K: Ok Yap | F: Meyve Ye\nDron: Q/Space Yukarı, Z/C/Shift Aşağı\nAteşte [E]: Et ile iyileş | Kamp Ateşi: Et pişir", "en": "Keys:\nWASD: Move | Space: Jump | Esc: Menu | Tab: Inventory\nE: Interact / Drone / Campfire | Left Click: Shoot / Water Spray\n1: Stone | 2: Arrow | 3: Crossbow (RMB: zoom) | K: Craft Arrow | F: Eat Fruit\nDrone: Q/Space Up, Z/C/Shift Down\nFire [E]: Heal with Meat | Campfire: Cook Meat"},
	"setting.aa": {"tr": "Anti-Aliasing (MSAA)", "en": "Anti-Aliasing (MSAA)"},
	"setting.fog": {"tr": "Sis (Fog)", "en": "Fog"},
	"setting.shadows": {"tr": "Gölgeler", "en": "Shadows"},
	"setting.language": {"tr": "Dil", "en": "Language"},
	"setting.sensitivity": {"tr": "Fare Hassasiyeti", "en": "Mouse Sensitivity"},
	"setting.fullscreen": {"tr": "Tam Ekran", "en": "Fullscreen"},
	"settings.advanced": {"tr": "Gelişmiş Ayarlar", "en": "Advanced Settings"},
	"lang.tr": {"tr": "Türkçe", "en": "Turkish"},
	"lang.en": {"tr": "English", "en": "English"},
	"setting.off": {"tr": "Kapalı", "en": "Off"},
	"setting.volume": {"tr": "Ses", "en": "Volume"},
	"warning.low_battery": {"tr": "Pil düşük! Şarj pad'ine dönülüyor...", "en": "Low battery! Returning to charging pad..."},
	"drone.warning": {"tr": "⚠️ Pil düşük!", "en": "⚠️ Low battery!"},
	# Player HUD
	"hud.bag": {"tr": "🎒 %d/%d  [%s | K: Ok | F: Meyve | Tab: Çanta]", "en": "🎒 %d/%d  [%s | K: Arrow | F: Fruit | Tab: Bag]"},
	"hud.interact": {"tr": "[E] Etkileşim", "en": "[E] Interact"},
	"toast.bag_full": {"tr": "Çanta dolu!", "en": "Bag full!"},
	"grab.label": {"tr": "Nesne tutuldu (sağ tık: bırak)", "en": "Object grabbed (right click: release)"},
	"gameover.title": {"tr": "Oyun Bitti", "en": "Game Over"},
	"gameover.stats": {"tr": "İstatistikler:\nGün: %d\nEt: %d | Odun: %d | Meyve: %d | Ok: %d", "en": "Stats:\nDay: %d\nMeat: %d | Wood: %d | Fruit: %d | Arrow: %d"},
	"gameover.btn": {"tr": "Yeniden Başla", "en": "Restart"},
	"gameover.checkpoint": {"tr": "Son Checkpoint'e Dön", "en": "Return to Checkpoint"},
	"gameover.lastsave": {"tr": "Son Kayıttan Devam", "en": "Continue from Last Save"},
	"cookingpot": {"tr": "Tencere", "en": "CookingPot"},
	"chargingpad": {"tr": "Şarj Padı", "en": "ChargingPad"},
	# World HUD
	"hud.fire": {"tr": "🔥 %d/%d", "en": "🔥 %d/%d"},
	"hud.day": {"tr": "📅 %d", "en": "📅 Day %d"},
	"hud.clock": {"tr": "🕐 %02d:%02d", "en": "🕐 %02d:%02d"},
	"hud.bag_short": {"tr": "🎒 0/30", "en": "🎒 0/30"},
	"hud.compass": {"tr": "Pusula: %s (%d°)", "en": "Compass: %s (%d°)"},
	"hud.drone": {"tr": "▼ Dron (%dm)", "en": "▼ Drone (%dm)"},
	"hud.portal": {"tr": "▼ Portal (%dm)", "en": "▼ Portal (%dm)"},
	"loot.got": {"tr": "✨ +%d %s", "en": "✨ +%d %s"},
	"loot.heal": {"tr": "✨ +%d can", "en": "✨ +%d HP"},
	"hud.mission": {"tr": "Görev: Dronu [E] ile kullan, [Sol Tık] ile su püskürtüp yangınları söndür.", "en": "Mission: Use drone with [E], spray water with [Left Click] to extinguish fires."},
	"hud.mission_done": {"tr": "Görev Tamamlandı: Tüm yangınlar söndürüldü!", "en": "Mission Complete: All fires extinguished!"},
	"hud.score": {"tr": "Skor: %d", "en": "Score: %d"},
	"hud.quest": {"tr": "Görev: %s %d/%d (+%d puan)", "en": "Quest: %s %d/%d (+%d pts)"},
	"quest.fire": {"tr": "Yangın Söndür", "en": "Extinguish Fire"},
	"quest.meat": {"tr": "Et Topla", "en": "Collect Meat"},
	"quest.wood": {"tr": "Odun Topla", "en": "Collect Wood"},
	"quest.fruit": {"tr": "Meyve Topla", "en": "Collect Fruit"},
	"quest.cooked": {"tr": "Pişmiş Et Hazırla", "en": "Cook Meat"},
	"quest.npc_rabbit": {"tr": "Şirin Dayı: 3 Tavşan Avla", "en": "Uncle Sirin: Hunt 3 Rabbits"},
	"quest.bear": {"tr": "Mağara Boss'unu Yen", "en": "Defeat the Cave Boss"},
	"quest.gul": {"tr": "Gül Ana'ya 3 Elma Getir", "en": "Bring 3 Apples to Granny Gul"},
	"quest.eagle": {"tr": "Kartal Boss'unu Yen", "en": "Defeat the Eagle Boss"},
	"questlog.title": {"tr": "📋 Görevler", "en": "📋 Quests"},
	"questlog.todo": {"tr": "Yapılacaklar", "en": "To Do"},
	"questlog.done": {"tr": "Yapılanlar", "en": "Done"},
	"questlog.all": {"tr": "Tümü", "en": "All"},
	"notice.npc_hello": {"tr": "🧓 Şirin Dayı: Selam, iyi avlar!", "en": "🧓 Uncle Sirin: Hello, happy hunting!"},
	"notice.npc_quest": {"tr": "🧓 Şirin Dayı: 3 tavşan avla!", "en": "🧓 Uncle Sirin: Hunt 3 rabbits!"},
	"notice.quest_fail": {"tr": "Görev tamamlanamadı: %s", "en": "Quest failed: %s"},
	"notice.quest_done": {"tr": "Görev tamamlandı: %s  +%d puan!", "en": "Quest completed: %s  +%d pts!"},
	"notice.basket": {"tr": "🏀 Basketbol! +%d puan", "en": "🏀 Basket! +%d pts"},
	"notice.sleep": {"tr": "😴 İyi uykular... Gün %d", "en": "😴 Sleep well... Day %d"},
	"notice.cave_closed": {"tr": "🔒 Mağara geçidi kapalı: önce 3 tavşan avla!", "en": "🔒 Passage sealed: hunt 3 rabbits first!"},
	"notice.cave_open": {"tr": "🔓 Mağara geçidi açıldı! İçeride büyük bir tehlike var...", "en": "🔓 The cave passage opened! A great danger lurks inside..."},
	"notice.cave_done": {"tr": "🏆 Boss yenildi! Ödülünü aldın: ARBALET", "en": "🏆 Boss defeated! Claim your reward: CROSSBOW"},
	"notice.arena_enter": {"tr": "⚠️ BOSS ARENASI - Dikkatli ol!", "en": "⚠️ BOSS ARENA - Watch out!"},
	"notice.boss_down": {"tr": "👑 Boss ayı yenildi! Ödül: ARBALET!", "en": "👑 Boss bear defeated! Reward: CROSSBOW!"},
	"notice.back_home": {"tr": "Ana haritaya dönüldü.", "en": "Returned to the main world."},
	"notice.gul_quest": {"tr": "👵 Gül Ana: Evlat, bana 3 elma getirir misin? Külübemin ardındaki geçitten dağa çıkacaksın.", "en": "👵 Granny Gul: Child, could you bring me 3 apples? You'll pass through the path behind my hut up the mountain."},
	"notice.gul_need": {"tr": "👵 Gül Ana: Henüz %d/3 elma getirmedin.", "en": "👵 Granny Gul: You haven't brought %d/3 apples yet."},
	"notice.gul_done": {"tr": "👵 Gül Ana: Aferin evlat! 🎉 Geçit açıldı! +50 can. Dağdaki kızı kurtar!", "en": "👵 Granny Gul: Well done child! 🎉 The passage is open! +50 HP. Save the girl on the mountain!"},
	"notice.gul_locked": {"tr": "👵 Gül Ana: Geçit kapalı — önce bana 3 elma getirmelisin.", "en": "👵 Granny Gul: The passage is sealed — bring me 3 apples first."},
	"notice.gul_greet": {"tr": "👵 Gül Ana: Aferin evlat, kızı kurtardın! İyi yolculuklar.", "en": "👵 Granny Gul: Well done child, you saved the girl! Safe travels."},
	"notice.npc_done": {"tr": "🧓 Şirin Dayı: Aferin evlat, ayı işini bitirdin! İyi avlar.", "en": "🧓 Uncle Sirin: Well done child, the bear is dealt with! Good hunting."},
	"notice.eagle_down": {"tr": "🦅 Kartal yenildi! Kızı kurtardın! Ödüllerin yerde — hediye eşyaları topla!", "en": "🦅 Eagle defeated! You saved the girl! Rewards are on the ground — collect the gifts!"},
	"notice.eagle_done": {"tr": "🏆 Kartal arenasi temizlendi. Gül Ana'nın hediyeleri burada.", "en": "🏆 Eagle arena cleared. Granny Gul's gifts are here."},
	"chest.title": {"tr": "📦 Sandık", "en": "📦 Chest"},
	"storage.bag": {"tr": "🎒 Çantan", "en": "🎒 Your Bag"},
	"storage.chest": {"tr": "📦 Sandık", "en": "📦 Chest"},
	"storage.hint": {"tr": "Oklarla eşya taşı  •  Esc: Kapat", "en": "Use arrows to move items  •  Esc: Close"},
	"compass.n": {"tr": "K", "en": "N"},
	# Inventory
	"inv.title": {"tr": "🎒 Çanta", "en": "🎒 Bag"},
	"inv.tab.bag": {"tr": "🎒 Çanta", "en": "🎒 Bag"},
	"inv.tab.craft": {"tr": "⚒️ Üretim", "en": "⚒️ Craft"},
	"inv.tab.food": {"tr": "🍽️ Yemek", "en": "🍽️ Food"},
	"inv.tab.quest": {"tr": "📋 Görevler", "en": "📋 Quests"},
	"inv.hint": {"tr": "Tab / I: Kapat  •  Kamp Ateşi: Et pişirir", "en": "Tab / I: Close  •  Campfire: Cook meat"},
	"inv.resources": {"tr": "📦 Kaynaklar", "en": "📦 Resources"},
	"inv.crafting": {"tr": "⚒️ Üretim", "en": "⚒️ Crafting"},
	"inv.food": {"tr": "🍽️ Yiyecek", "en": "🍽️ Food"},
	"inv.close": {"tr": "❌ Kapat", "en": "❌ Close"},
	"inv.total": {"tr": "Toplam: %d g / %d g", "en": "Total: %d g / %d g"},
	"item.meat": {"tr": "Et", "en": "Meat"},
	"item.cooked": {"tr": "Pişmiş Et", "en": "Cooked Meat"},
	"item.dried": {"tr": "Kurutulmuş Et", "en": "Dried Meat"},
	"item.wood": {"tr": "Odun", "en": "Wood"},
	"item.arrow": {"tr": "Ok", "en": "Arrow"},
	"item.fruit": {"tr": "Meyve", "en": "Fruit"},
	"item.apple": {"tr": "Elma", "en": "Apple"},
	"item.crossbow": {"tr": "Arbalet", "en": "Crossbow"},
	"item.stone": {"tr": "Taş", "en": "Stone"},
	"trade.title": {"tr": "🧺 Tacir Eren", "en": "🧺 Merchant Eren"},
	"trade.sell": {"tr": "Sat (envantersiz)", "en": "Sell (from bag)"},
	"trade.buy": {"tr": "Zırhlar", "en": "Armors"},
	"trade.sell_btn": {"tr": "SAT", "en": "SELL"},
	"trade.buy_btn": {"tr": "AL", "en": "BUY"},
	"trade.armor_desc": {"tr": "%s (−%d%% hasar)", "en": "%s (−%d%% damage)"},
	"armor.armor1": {"tr": "Deri Zırh", "en": "Leather Armor"},
	"armor.armor2": {"tr": "Demir Zırh", "en": "Iron Armor"},
	"armor.armor3": {"tr": "Efsanevi Zırh", "en": "Legendary Armor"},
	"craft.arrows": {"tr": "🏹 Ok x3 üret  —  🪵 Odun x1", "en": "🏹 Craft 3 Arrows  —  🪵 1 Wood"},
	"craft.dried": {"tr": "🥩 Kurutulmuş Et  —  🍖 Et x2", "en": "🥩 Dried Meat  —  🍖 2 Meat"},
	"eat.meat": {"tr": "🍖 Çiğ Et ye  (+10 can)", "en": "🍖 Eat Raw Meat  (+10 HP)"},
	"eat.cooked": {"tr": "🍗 Pişmiş Et ye  (+40 can)", "en": "🍗 Eat Cooked Meat  (+40 HP)"},
	"eat.dried": {"tr": "🥩 Kurutulmuş Et ye  (+25 can)", "en": "🥩 Eat Dried Meat  (+25 HP)"},
	"eat.fruit": {"tr": "🍎 Meyve ye  (+10 can)", "en": "🍎 Eat Fruit  (+10 HP)"},
	# Küçük Kız
	"girl.name": {"tr": "Seren", "en": "Seren"},
	"girl.hi": {"tr": "👧 Merhaba! Ben dağdan kaçtım, artık burada yaşıyorum. Çok teşekkür ederim!", "en": "👧 Hello! I escaped from the mountain and live here now. Thank you so much!"},
	"girl.chat": {"tr": "👧 Gül Ana ve Şirin Dayı çok iyi. Sen de yiyecek bir şeyler buldun mu?", "en": "👧 Granny Gul and Uncle Sirin are very kind. Did you find any food?"},
	"girl.health_gift": {"tr": "🎁 Sağlık Hediyesi (+10 can)", "en": "🎁 Health Gift (+10 HP)"},
	"girl.food_gift": {"tr": "🍎 Hediye Ver (yiyecek)", "en": "🍎 Give Food Gift"},
	"girl.health_done": {"tr": "👧 Çok teşekkürler! Kendimi daha iyi hissediyorum! (+10 can)", "en": "👧 Thank you so much! I feel much better! (+10 HP)"},
	"girl.thanks1": {"tr": "👧 Çok lezzetli! Teşekkür ederim!", "en": "👧 So delicious! Thank you!"},
	"girl.thanks2": {"tr": "👧 Bu benim için harika! ♡", "en": "👧 This is wonderful for me! ♡"},
	"girl.thanks3": {"tr": "👧 Artık daha güçlü hissediyorum! Teşekkürler!", "en": "👧 I feel stronger now! Thank you!"},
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
