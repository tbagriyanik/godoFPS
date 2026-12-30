class_name GameSettings
extends RefCounted

## Erişilebilirlik ve genel oyun ayarları (user://save.cfg "settings" bölümü).
## InputBindings'ten ayrı tutulur: tuşlar orada, grafik/erişilebilirlik burada.

static var fov: float = 75.0          # oyuncu kamera FOV'u
static var ui_scale: float = 100.0    # HUD/UI ölçeği %
static var camera_shake: bool = true  # kamera sarsıntısı (ileride shake kodu için)
static var shake_intensity: float = 100.0  # kamera sarsıntısı şiddeti %
static var motion_blur: float = 0.0   # hareket bulanıklığı % (0=kapalı)
static var colorblind: bool = false   # renk körü dostu HUD
static var colorblind_mode: int = 0   # 0=normal, 1=protanopi, 2=deuteranopi, 3=tritanopi dostu palet
static var touch_controls: int = 0    # 0=otomatik, 1=açık, 2=kapalı
static var touch_scale: float = 100.0 # mobil düğme boyutu %
static var subtitle_size: float = 100.0  # altyazı/diyalog yazı boyutu %
static var subtitle_bg: float = 60.0     # altyazı arka plan opaklığı %
## Yeni kurulumlarda video için hedeflenen yüksek görsel kaliteyle başla.
## Kullanıcının user://save.cfg içindeki seçimi varsa o seçim korunur.
static var quality: int = 3           # GraphicsQuality.Level (0=düşük, 1=orta, 2=yüksek, 3=ultra, 4=özel)
static var ai_mode: int = 0           # 0=otomatik, 1=açık, 2=kapalı
static var ai_model: String = "qwen3:4b"
static var ai_url: String = "http://127.0.0.1:11434/api/generate"
static var ai_chat_url: String = "http://127.0.0.1:11434/api/chat"
static var ai_tts_enabled: bool = false
static var ai_connection_available: bool = true
## Harita işaretçisi kategori filtreleri: npc/quest/resource anahtarları.
## "poi" türü her zaman gösterilir (kritik dünya noktaları).
static var map_filters: Dictionary = {"npc": true, "quest": true, "resource": true}

static var _loaded: bool = false

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") != OK or not cfg.has_section("settings"):
		return
	fov = float(cfg.get_value("settings", "fov", 75.0))
	ui_scale = float(cfg.get_value("settings", "ui_scale", 100.0))
	camera_shake = bool(cfg.get_value("settings", "camera_shake", true))
	shake_intensity = float(cfg.get_value("settings", "shake_intensity", 100.0))
	motion_blur = float(cfg.get_value("settings", "motion_blur", 0.0))
	colorblind = bool(cfg.get_value("settings", "colorblind", false))
	colorblind_mode = int(cfg.get_value("settings", "colorblind_mode", 0))
	touch_controls = int(cfg.get_value("settings", "touch_controls", 0))
	touch_scale = float(cfg.get_value("settings", "touch_scale", 100.0))
	subtitle_size = float(cfg.get_value("settings", "subtitle_size", 100.0))
	subtitle_bg = float(cfg.get_value("settings", "subtitle_bg", 60.0))
	# İlk açılışta yüksek kaliteyle başlasın; kayıt varsa o değer korunur.
	quality = int(cfg.get_value("settings", "quality", 3))
	ai_mode = clampi(int(cfg.get_value("settings", "ai_mode", 0)), 0, 2)
	ai_model = str(cfg.get_value("settings", "ai_model", "qwen3:4b"))
	ai_url = str(cfg.get_value("settings", "ai_url", "http://127.0.0.1:11434/api/generate"))
	ai_tts_enabled = bool(cfg.get_value("settings", "ai_tts_enabled", false))
	var mf: Variant = cfg.get_value("settings", "map_filters", null)
	if mf is Dictionary:
		for k in mf.keys():
			map_filters[str(k)] = bool(mf[k])

## Kaydedilmiş ayarların diskten okunmasını garanti eder.
static func ensure_loaded() -> void:
	_ensure_loaded()

static func ai_available() -> bool:
	_ensure_loaded()
	return ai_mode != 2 and ai_connection_available

static func mark_ai_connection_failed() -> void:
	ai_connection_available = false

static func mark_ai_connection_restored() -> void:
	ai_connection_available = true

static func load_from(cfg: ConfigFile) -> void:
	_ensure_loaded()
	if not cfg.has_section("settings"):
		return
	fov = float(cfg.get_value("settings", "fov", fov))
	ui_scale = float(cfg.get_value("settings", "ui_scale", ui_scale))
	camera_shake = bool(cfg.get_value("settings", "camera_shake", camera_shake))
	shake_intensity = float(cfg.get_value("settings", "shake_intensity", shake_intensity))
	motion_blur = float(cfg.get_value("settings", "motion_blur", motion_blur))
	colorblind = bool(cfg.get_value("settings", "colorblind", colorblind))
	colorblind_mode = int(cfg.get_value("settings", "colorblind_mode", colorblind_mode))
	touch_controls = int(cfg.get_value("settings", "touch_controls", touch_controls))
	touch_scale = float(cfg.get_value("settings", "touch_scale", touch_scale))
	subtitle_size = float(cfg.get_value("settings", "subtitle_size", subtitle_size))
	subtitle_bg = float(cfg.get_value("settings", "subtitle_bg", subtitle_bg))
	# Anahtar yoksa yüksek kalite kullanılır; kayıt varsa o değer korunur.
	quality = int(cfg.get_value("settings", "quality", 3))
	ai_mode = clampi(int(cfg.get_value("settings", "ai_mode", ai_mode)), 0, 2)
	ai_model = str(cfg.get_value("settings", "ai_model", ai_model))
	ai_url = str(cfg.get_value("settings", "ai_url", ai_url))
	ai_tts_enabled = bool(cfg.get_value("settings", "ai_tts_enabled", ai_tts_enabled))
	var mf2: Variant = cfg.get_value("settings", "map_filters", null)
	if mf2 is Dictionary:
		for k in mf2.keys():
			map_filters[str(k)] = bool(mf2[k])

static func store_to(cfg: ConfigFile) -> void:
	# Kaydetmeden önce diskteki değerleri yükle: aksi halde kaydedilmemiş
	# kalite (varsayılan "Yüksek") dosyadaki gerçek tercihi ezer.
	_ensure_loaded()
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "ui_scale", ui_scale)
	cfg.set_value("settings", "camera_shake", camera_shake)
	cfg.set_value("settings", "shake_intensity", shake_intensity)
	cfg.set_value("settings", "motion_blur", motion_blur)
	cfg.set_value("settings", "colorblind", colorblind)
	cfg.set_value("settings", "colorblind_mode", colorblind_mode)
	cfg.set_value("settings", "touch_controls", touch_controls)
	cfg.set_value("settings", "touch_scale", touch_scale)
	cfg.set_value("settings", "subtitle_size", subtitle_size)
	cfg.set_value("settings", "subtitle_bg", subtitle_bg)
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "ai_mode", ai_mode)
	cfg.set_value("settings", "ai_model", ai_model)
	cfg.set_value("settings", "ai_url", ai_url)
	cfg.set_value("settings", "ai_tts_enabled", ai_tts_enabled)
	cfg.set_value("settings", "map_filters", map_filters.duplicate())

## Tüm CanvasLayer'lara UI ölçeği uygular.
static func apply_ui_scale(tree: SceneTree) -> void:
	var k := clampf(ui_scale / 100.0, 0.5, 2.0)
	for layer in tree.root.find_children("*", "CanvasLayer", true, false):
		if layer.get("scale") is Vector2:
			layer.scale = Vector2(k, k)

static func touch_enabled() -> bool:
	_ensure_loaded()
	if touch_controls == 1:
		return true
	if touch_controls == 2:
		return false
	# Otomatik: mobil platformda veya ilk dokunma olayıyla açılır
	# (touch_controls.gd ilk InputEventScreenTouch'ta görünür olur)
	var dn := OS.get_name()
	return dn == "Android" or dn == "iOS"
