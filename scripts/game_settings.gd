class_name GameSettings
extends RefCounted

## Erişilebilirlik ve genel oyun ayarları (user://save.cfg "settings" bölümü).
## InputBindings'ten ayrı tutulur: tuşlar orada, grafik/erişilebilirlik burada.

static var fov: float = 75.0          # oyuncu kamera FOV'u
static var ui_scale: float = 100.0    # HUD/UI ölçeği %
static var camera_shake: bool = true  # kamera sarsıntısı (ileride shake kodu için)
static var colorblind: bool = false   # renk körü dostu HUD
static var touch_controls: int = 0    # 0=otomatik, 1=açık, 2=kapalı
static var quality: int = 2           # GraphicsQuality.Level (0=düşük, 1=orta, 2=yüksek, 3=özel)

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
	colorblind = bool(cfg.get_value("settings", "colorblind", false))
	touch_controls = int(cfg.get_value("settings", "touch_controls", 0))
	# Eski kayıtlarda "quality" anahtarı yok: elle ayarlanmış değerler korunur.
	quality = int(cfg.get_value("settings", "quality", 3))

## Kaydedilmiş ayarların diskten okunmasını garanti eder.
static func ensure_loaded() -> void:
	_ensure_loaded()

static func load_from(cfg: ConfigFile) -> void:
	_ensure_loaded()
	if not cfg.has_section("settings"):
		return
	fov = float(cfg.get_value("settings", "fov", fov))
	ui_scale = float(cfg.get_value("settings", "ui_scale", ui_scale))
	camera_shake = bool(cfg.get_value("settings", "camera_shake", camera_shake))
	colorblind = bool(cfg.get_value("settings", "colorblind", colorblind))
	touch_controls = int(cfg.get_value("settings", "touch_controls", touch_controls))
	# Anahtar yoksa eski kayıt kabul edilir: elle ayarlanmış değerler korunur (Özel).
	quality = int(cfg.get_value("settings", "quality", 3))

static func store_to(cfg: ConfigFile) -> void:
	# Kaydetmeden önce diskteki değerleri yükle: aksi halde kaydedilmemiş
	# kalite (varsayılan "Yüksek") dosyadaki gerçek tercihi ezer.
	_ensure_loaded()
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "ui_scale", ui_scale)
	cfg.set_value("settings", "camera_shake", camera_shake)
	cfg.set_value("settings", "colorblind", colorblind)
	cfg.set_value("settings", "touch_controls", touch_controls)
	cfg.set_value("settings", "quality", quality)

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
