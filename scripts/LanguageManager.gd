class_name LanguageManager
extends RefCounted

## Tek merkezi dil yöneticisi. Tüm UI scriptleri buradan dil ve çeviri alır.
## Static sınıf: örnek/autoload gerekmez, LanguageManager.t("key") şeklinde kullanılır.

static var lang: String = "tr" # "tr" veya "en"
static var _loaded: bool = false
## Oyun sürümü: menü ve yükleme ekranı buradan okur. Sürüm yükseltince sadece burayı değiştir.
static var GAME_VERSION := "1.7"

const LD := preload("res://scripts/language_data.gd")

## Geriye uyumluluk: eski kod LanguageManager.TEXTS ile erişiyorsa buradan yönlendirilir.
static var TEXTS: Dictionary:
	get:
		return LD.TEXTS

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
	var entry: Dictionary = LD.TEXTS.get(key, {})
	return str(entry.get(lang, entry.get("tr", key)))
