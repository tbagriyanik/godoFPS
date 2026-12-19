class_name InputBindings
extends RefCounted

## Merkezi tuş bağlama sistemi. Tüm oyun içi tuşlar burada tanımlanır,
## kullanıcı Ayarlar > Kontroller sekmesinden yeniden bağlayabilir.
## Değerler user://save.cfg içindeki "keybinds" bölümünde saklanır.

# action -> varsayılan keycode
const DEFAULT_BINDS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"crouch": KEY_CTRL,
	"interact": KEY_E,
	"weapon_stone": KEY_1,
	"weapon_arrow": KEY_2,
	"weapon_crossbow": KEY_3,
	"weapon_melee": KEY_4,
	"ammo_next": KEY_X,
	"quick_eat": KEY_F,
	"dog_call": KEY_R,
	"flashlight": KEY_L,
	"inventory": KEY_TAB,
	"map": KEY_M,
	"drone_up": KEY_Q,
	"drone_down": KEY_Z,
	"build": KEY_B,
	"quick_wheel": KEY_G,
		"npc_poison": KEY_4, # Zehir/antidote NPC etkileşimi
	"minimap_toggle": KEY_V,
}

static var binds: Dictionary = {}
static var _loaded: bool = false

## Gamepad varsayılanları: action -> JOY_BUTTON_* (oyuncu 0 üzerinde yoklanır).
## move_* için sol analog, look için sağ analog player._process'te okunur.
const JOY_BINDS := {
	"jump": JOY_BUTTON_A,
	"crouch": JOY_BUTTON_B,
	"interact": JOY_BUTTON_X,
	"inventory": JOY_BUTTON_Y,
	"map": JOY_BUTTON_BACK,
	"quick_eat": JOY_BUTTON_DPAD_UP,
	"flashlight": JOY_BUTTON_DPAD_DOWN,
	"minimap_toggle": JOY_BUTTON_DPAD_LEFT,
	"quick_wheel": JOY_BUTTON_RIGHT_STICK,
	"dog_call": JOY_BUTTON_DPAD_RIGHT,
}

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	binds = DEFAULT_BINDS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") != OK:
		return
	if not cfg.has_section("keybinds"):
		return
	for action in DEFAULT_BINDS.keys():
		var v = cfg.get_value("keybinds", action, null)
		if v != null:
			binds[action] = int(v)

static func key_for(action: String) -> int:
	_ensure_loaded()
	return int(binds.get(action, DEFAULT_BINDS.get(action, KEY_NONE)))

static func is_pressed(action: String) -> bool:
	var k := key_for(action)
	if k != KEY_NONE and Input.is_key_pressed(k):
		return true
	var jb: int = JOY_BINDS.get(action, -1)
	return jb >= 0 and Input.is_joy_button_pressed(0, jb)

## Basılı tutma sorgusu: bağlanan tuş + ok tuşları (hareket) yedekleri.
static func move_pressed(action: String) -> bool:
	var k := key_for(action)
	if k != KEY_NONE and Input.is_key_pressed(k):
		return true
	match action:
		"move_forward":
			return Input.is_key_pressed(KEY_UP)
		"move_back":
			return Input.is_key_pressed(KEY_DOWN)
		"move_left":
			return Input.is_key_pressed(KEY_LEFT)
		"move_right":
			return Input.is_key_pressed(KEY_RIGHT)
	return false

## InputEventKey/InputEventJoypadButton için: basıldı mı ve bağlanan tuş/düğmeyle eşleşiyor mu.
static func event_is(action: String, event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key_for(action)
	if event is InputEventJoypadButton:
		return event.pressed and JOY_BINDS.get(action, -1) == event.button_index
	return false

static func set_bind(action: String, keycode: int) -> void:
	if not DEFAULT_BINDS.has(action):
		return
	_ensure_loaded()
	binds[action] = keycode
	save_binds()

static func reset_binds() -> void:
	binds = DEFAULT_BINDS.duplicate()
	save_binds()

static func save_binds() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	for action in binds.keys():
		cfg.set_value("keybinds", action, int(binds[action]))
	cfg.save("user://save.cfg")

## Tuşu insan okunur etiket olarak döndürür (ör. "E", "Space", "Shift").
static func label_for(action: String) -> String:
	var k := key_for(action)
	if k == KEY_NONE:
		return "—"
	var ev := InputEventKey.new()
	ev.keycode = k as Key
	var s := ev.as_text()
	if s == "":
		s = OS.get_keycode_string(k)
	return s if s != "" else str(k)

## Kontroller sekmesinde listelenecek eylemler (görünen ad + açıklama).
const ACTION_LABELS := {
	"move_forward": "Hareket İleri",
	"move_back": "Hareket Geri",
	"move_left": "Hareket Sol",
	"move_right": "Hareket Sağ",
	"jump": "Zıpla",
	"sprint": "Koş",
	"crouch": "Çömel / Eğil",
	"interact": "Etkileşim",
	"weapon_stone": "Silah: Taş",
	"weapon_arrow": "Silah: Ok",
	"weapon_crossbow": "Silah: Arbalet",
	"weapon_melee": "Silah: Kılıç",
	"ammo_next": "Ok Türünü Değiştir",
	"quick_eat": "Hızlı Ye",
	"dog_call": "Köpeği Çağır",
	"flashlight": "Cep Feneri",
	"inventory": "Envanter",
	"map": "Harita",
	"drone_up": "Dron Yukarı",
	"drone_down": "Dron Aşağı",
	"build": "İnşaat Modu",
	"quick_wheel": "Hızlı Eşya Çarkı",
	"minimap_toggle": "Mini Harita Göster/Gizle",
	"npc_poison": "Necir Zehir", # Zehir/antidote NPC etkileşimi
}

static func actions() -> Array:
	return ACTION_LABELS.keys()
