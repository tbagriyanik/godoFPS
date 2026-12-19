class_name UIIcons
extends RefCounted

const ICON_PATHS := {
	"heart": "res://assets/ui_icons/heart.svg",
	"shield": "res://assets/ui_icons/shield.svg",
	"backpack": "res://assets/ui_icons/backpack.svg",
	"stamina": "res://assets/ui_icons/lightning_bolt.svg",
	"hunger": "res://assets/ui_icons/meat.svg",
	"thirst": "res://assets/ui_icons/droplet.svg",
	"stone": "res://assets/ui_icons/rocks.svg",
	"arrow": "res://assets/arrow.svg",
	"bow": "res://assets/ui_icons/bow_and_arrow.svg",
	"bolt": "res://assets/bolt.svg",
	"lock": "res://assets/ui_icons/lock.svg",
	"meat": "res://assets/meat.svg",
	"cooked_meat": "res://assets/cooked_meat.svg",
	"dried_meat": "res://assets/meat.svg",
	"fruit": "res://assets/pear.svg",
	"apple": "res://assets/apple.svg",
	"potato": "res://assets/potato.svg",
	"corn": "res://assets/corn.svg",
	"milk": "res://assets/milk.svg",
	"meal": "res://assets/meal.svg",
	"venom": "res://assets/venom.svg",
	"tonic": "res://assets/tonic.svg",
	"spice": "res://assets/spice.svg",
	"flashlight": "res://assets/flashlight.svg",
	"house": "res://assets/ui_icons/house.svg",
	"chat": "res://assets/ui_icons/dialogue.svg",
	"mushroom": "res://assets/mushroom.svg",
	"help": "res://assets/ui_icons/help.svg",
	"book": "res://assets/ui_icons/book_open.svg",
	"basket": "res://assets/ui_icons/shopping_basket.svg",
	"city": "res://assets/ui_icons/building.svg",
	"map": "res://assets/ui_icons/map.svg",
	"gift": "res://assets/ui_icons/gift.svg",
	"chest": "res://assets/ui_icons/chest.svg",
	"cave": "res://assets/ui_icons/black_hole.svg",
	"cart": "res://assets/ui_icons/shopping_cart.svg",
	"calendar": "res://assets/ui_icons/calendar.svg",
	"clock": "res://assets/ui_icons/clock.svg",
	"warning": "res://assets/ui_icons/danger.svg",
	"clipboard": "res://assets/ui_icons/clipboard.svg",
	"person": "res://assets/ui_icons/person.svg",
	"basketball": "res://assets/ui_icons/basketball.svg",
	"unlock": "res://assets/ui_icons/unlock.svg",
	"trophy": "res://assets/ui_icons/trophy.svg",
	"angry": "res://assets/ui_icons/angry_face.svg",
	"save": "res://assets/ui_icons/floppy_disk.svg",
	"rotate": "res://assets/ui_icons/arrows_clockwise.svg",
	"food": "res://assets/ui_icons/cup.svg",
	"check": "res://assets/ui_icons/checkmark.svg",
	"pickaxe": "res://assets/ui_icons/pickaxe.svg",
	"sword": "res://assets/ui_icons/sword.svg",
	"skull": "res://assets/ui_icons/skull.svg",
	"wave": "res://assets/ui_icons/wave.svg",
	"pencil": "res://assets/ui_icons/pencil.svg",
	"island": "res://assets/ui_icons/tree.svg",
	"bird": "res://assets/ui_icons/bird.svg",
	"coin": "res://assets/coin.svg",
	"cross": "res://assets/ui_icons/cross.svg",
	"door": "res://assets/ui_icons/door.svg",
	"hammer": "res://assets/ui_icons/hammer.svg",
	"star": "res://assets/ui_icons/star.svg",
	"down": "res://assets/ui_icons/arrow_down.svg",
	"dog": "res://assets/ui_icons/dog.svg",
	"square": "res://assets/ui_icons/square.svg",
}

const EMOJI_ICONS := [
	["🏙️", "city"],
	["🕳️", "cave"],
	["⚠️", "warning"],
	["⚒️", "hammer"],
	["🍽️", "food"],
	["⛏️", "pickaxe"],
	["⬇️", "down"],
	["🏝️", "island"],
	["📅", "calendar"],
	["🕐", "clock"],
	["📋", "clipboard"],
	["🏀", "basketball"],
	["😴", "clock"],
	["🐕", "dog"],
	["🔓", "unlock"],
	["👑", "trophy"],
	["😠", "angry"],
	["💾", "save"],
	["🦅", "bird"],
	["📦", "chest"],
	["🔄", "rotate"],
	["🆘", "help"],
	["⚒", "hammer"],
	["🍽", "food"],
	["❌", "cross"],
	["✔", "check"],
	["⬜", "square"],
	["✓", "check"],
	["🪙", "coin"],
	["👵", "person"],
	["🧓", "person"],
	["📜", "book"],
	["👧", "person"],
	["🎀", "gift"],
	["♡", "heart"],
	["🎵", "wave"],
	["❤", "heart"],
	["⛏", "pickaxe"],
	["🏆", "trophy"],
	["☠", "skull"],
	["🌊", "wave"],
	["✅", "check"],
	["✎", "pencil"],
	["🏝", "island"],
	["🗺️", "map"],
	["🗺", "map"],
	["🎒", "backpack"],
	["💧", "thirst"],
	["🍏", "apple"],
	["🥔", "potato"],
	["🌽", "corn"],
	["🥛", "milk"],
	["🔒", "lock"],
	["🚪", "door"],
	["⏳", "clock"],
	["⭐", "star"],
	["🏠", "house"],
	["💬", "chat"],
	["🍄", "mushroom"],
	["🧪", "venom"],
	["❓", "help"],
	["📖", "book"],
	["🧺", "basket"],
	["🎁", "gift"],
]

static var _texture_cache: Dictionary = {}

static func icon_texture(icon_id: String) -> Texture2D:
	if not ICON_PATHS.has(icon_id):
		push_error("UIIcons: bilinmeyen ikon: " + icon_id)
		return _fallback_texture(icon_id)
	if _texture_cache.has(icon_id):
		return _texture_cache[icon_id] as Texture2D
	var path: String = ICON_PATHS[icon_id]
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("UIIcons: SVG dosyası açılamadı: " + path)
		return _fallback_texture(icon_id)
	var image := Image.new()
	var error := image.load_svg_from_string(file.get_as_text())
	if error != OK or image.is_empty():
		push_warning("UIIcons: SVG ayrıştırılamadı: " + path)
		return _fallback_texture(icon_id)
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[icon_id] = texture
	return texture

static func _fallback_texture(icon_id: String) -> Texture2D:
	if _texture_cache.has(icon_id + "_fallback"):
		return _texture_cache[icon_id + "_fallback"] as Texture2D
	var image := Image.new()
	image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.6, 0.6, 0.6, 1.0))
	# Basit bir çarpı işareti çiz (eksik ikon işareti)
	for i in range(16):
		image.set_pixel(i, i, Color(1.0, 0.0, 0.0, 1.0))
		image.set_pixel(15 - i, i, Color(1.0, 0.0, 0.0, 1.0))
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[icon_id + "_fallback"] = texture
	return texture

static func make_texture_rect(icon_id: String, icon_size: Vector2, tint: Color = Color.WHITE) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = icon_texture(icon_id)
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

static func split_leading_emoji(text: String) -> Dictionary:
	var trimmed := text.strip_edges(true, false)
	for entry in EMOJI_ICONS:
		var emoji: String = entry[0]
		if trimmed.begins_with(emoji):
			return {
				"icon": entry[1],
				"text": trimmed.substr(emoji.length()).strip_edges(true, false),
			}
	return {}

static func set_rich_text(label: RichTextLabel, text: String, icon_size: int = 18) -> void:
	label.clear()
	var text_segment := ""
	var index := 0
	while index < text.length():
		var found := false
		for entry in EMOJI_ICONS:
			var emoji: String = entry[0]
			if text.substr(index, emoji.length()) != emoji:
				continue
			if not text_segment.is_empty():
				label.add_text(text_segment)
				text_segment = ""
			var texture := icon_texture(str(entry[1]))
			if texture != null:
				label.add_image(texture, icon_size, icon_size)
			index += emoji.length()
			found = true
			break
		if not found:
			text_segment += text.substr(index, 1)
			index += 1
	if not text_segment.is_empty():
		label.add_text(text_segment)

static func set_button_text(button: Button, text: String) -> void:
	var icon_info := split_leading_emoji(text)
	if icon_info.is_empty():
		button.text = text
		button.icon = null
		return
	button.text = str(icon_info.text)
	button.icon = icon_texture(str(icon_info.icon))
