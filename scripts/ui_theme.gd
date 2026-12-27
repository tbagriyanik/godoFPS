class_name UITheme
## Kodla kurulan arayüzlerde ortak ölçüler: standart boşluk (separation)
## ve panel iç boşluğu (padding) değerleri.

const SPACE_XS := 4   # çok sıkı iç gruplar
const SPACE_SM := 8   # varsayılan öğe aralığı
const SPACE_MD := 12
const SPACE_LG := 16
const PANEL_PAD := 14 # panel kenarından içeri boşluk
const COL_GAP := 32   # yan yana kolonlar arası
const EDGE_MARGIN := 40 # ekran kenarından pencereye boşluk

## Ayarlardan seçilebilen UI vurgu renkleri.
const ACCENT_NAMES := [
	"theme.blue", "theme.orange", "theme.purple",
	"theme.green", "theme.red", "theme.yellow"
]
const ACCENT_COLORS := [
	Color(0.45, 0.75, 1.0),
	Color(1.0, 0.62, 0.25),
	Color(0.72, 0.5, 1.0),
	Color(0.30, 0.85, 0.45),
	Color(0.95, 0.28, 0.30),
	Color(0.95, 0.82, 0.20),
]
static var accent_idx := 0
static var _theme_res: Theme = null

static func accent_color() -> Color:
	return ACCENT_COLORS[clampi(accent_idx, 0, ACCENT_COLORS.size() - 1)]

## Vurgu rengini değiştirir ve paylaşılan proje temasındaki stilleri
## canlı olarak yeniden boyar (açık pencereler anında güncellenir).
static func set_accent(idx: int) -> void:
	accent_idx = clampi(idx, 0, ACCENT_COLORS.size() - 1)
	_apply_accent(accent_color())

static func _theme() -> Theme:
	if _theme_res == null:
		_theme_res = load("res://assets/ui_theme.tres")
	return _theme_res

static func _apply_accent(a: Color) -> void:
	var th := _theme()
	if th == null:
		return
	var edge := Color(a.r, a.g, a.b, 0.55)
	# Buton vurguları (OptionButton/MenuButton/CheckButton aynı
	# StyleBoxFlat'leri paylaştığı için hepsi birlikte güncellenir)
	for n in ["hover", "hover_pressed", "focus"]:
		var sb := th.get_stylebox(n, "Button") as StyleBoxFlat
		if sb:
			sb.border_color = edge
	var pb := th.get_stylebox("pressed", "Button") as StyleBoxFlat
	if pb:
		pb.bg_color = Color(a.r * 0.35, a.g * 0.35, a.b * 0.4, 0.95)
		pb.border_color = Color(a.r, a.g, a.b, 0.4)
	# Seçili sekme
	var ts := th.get_stylebox("tab_selected", "TabBar") as StyleBoxFlat
	if ts:
		ts.bg_color = Color(0.08 + a.r * 0.12, 0.09 + a.g * 0.12, 0.13 + a.b * 0.16, 0.98)
		ts.border_color = Color(a.r, a.g, a.b, 0.7)
	var thover := th.get_stylebox("tab_hovered", "TabBar") as StyleBoxFlat
	if thover:
		thover.border_color = edge
	# Can/çanta çubukları dolgusu
	var pf := th.get_stylebox("fill", "ProgressBar") as StyleBoxFlat
	if pf:
		pf.bg_color = Color(a.r, a.g, a.b, 0.95)
	# Slider tutamaçları
	for ct in ["HSlider", "VSlider"]:
		var g := th.get_stylebox("grabber_area", ct) as StyleBoxFlat
		if g:
			g.bg_color = Color(a.r, a.g, a.b, 0.95)
		var gh := th.get_stylebox("grabber_area_highlight", ct) as StyleBoxFlat
		if gh:
			gh.bg_color = a.lightened(0.25)
		var gp := th.get_stylebox("grabber_area_pressed", ct) as StyleBoxFlat
		if gp:
			gp.bg_color = a.darkened(0.2)
	# Kaydırıcı çubuğu tutamacı
	for ct in ["VScrollBar", "HScrollBar"]:
		var sg := th.get_stylebox("grabber", ct) as StyleBoxFlat
		if sg:
			sg.bg_color = Color(a.r, a.g, a.b, 0.9)
		var sgh := th.get_stylebox("grabber_highlight", ct) as StyleBoxFlat
		if sgh:
			sgh.bg_color = a.lightened(0.2)
	# Metin kutusu odak çerçevesi
	var lf := th.get_stylebox("focus", "LineEdit") as StyleBoxFlat
	if lf:
		lf.border_color = Color(a.r, a.g, a.b, 0.8)
	# Temasız panellerin çerçevesi hafif accent alsın
	var pp := th.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	if pp:
		pp.border_color = Color(a.r, a.g, a.b, 0.3)

## Koyu zeminli, köşeleri yuvarlatılmış ve standart padding'li panel.
## pad: iç boşluk (panel içindeki satırlar için daha küçük verilebilir).
static func panel(pad: int = PANEL_PAD) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.13, 0.96)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p

static func vbox(sep: int = SPACE_SM) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", sep)
	return c

static func hbox(sep: int = SPACE_SM) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", sep)
	return c

static func grid(hsep: int = SPACE_SM, vsep: int = SPACE_SM) -> GridContainer:
	var c := GridContainer.new()
	c.add_theme_constant_override("h_separation", hsep)
	c.add_theme_constant_override("v_separation", vsep)
	return c

## Sohbet balonu satırı: is_user=true ise sağda, değilse solda.
## kind: "user" | "ai" | "fallback" — fallback balonu farklı tonda gösterilir.
static func chat_bubble_row(is_user: bool, kind: String, speaker: String, text: String, timestamp: String = "") -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 0)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_stretch_ratio = 1.0
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_stretch_ratio = 3.0
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	if is_user:
		sb.bg_color = Color(0.16, 0.32, 0.55, 0.95)
		sb.border_color = Color(0.45, 0.65, 0.95, 0.45)
	elif kind == "fallback":
		sb.bg_color = Color(0.16, 0.14, 0.09, 0.95)
		sb.border_color = Color(0.85, 0.7, 0.35, 0.4)
	else:
		sb.bg_color = Color(0.11, 0.12, 0.17, 0.95)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.12)
	bubble.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var speaker_label := Label.new()
	speaker_label.text = speaker
	speaker_label.add_theme_font_override("font", chat_font())
	speaker_label.add_theme_font_size_override("font_size", 12)
	speaker_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.95))
	var content := Label.new()
	content.text = text
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_font_override("font", chat_font())
	content.add_theme_font_size_override("font_size", 15)
	vb.add_child(speaker_label)
	vb.add_child(content)
	if not timestamp.is_empty():
		var time_label := Label.new()
		time_label.text = timestamp
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		time_label.add_theme_font_override("font", chat_font())
		time_label.add_theme_font_size_override("font_size", 10)
		time_label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88, 0.78))
		vb.add_child(time_label)
	bubble.add_child(vb)
	if is_user:
		row.add_child(spacer)
		row.add_child(bubble)
	else:
		row.add_child(bubble)
		row.add_child(spacer)
	return row

static var _chat_font: FontVariation = null

## Sohbet metinleri için emoji gliflerini de kapsayan font:
## tema varsayılanının üstüne sistem emoji fontu fallback olarak eklenir.
static func chat_font() -> Font:
	if _chat_font == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		var emoji_font := SystemFont.new()
		emoji_font.font_names = PackedStringArray(["Segoe UI Emoji", "Noto Color Emoji", "Apple Color Emoji"])
		fv.fallbacks = [emoji_font]
		_chat_font = fv
	return _chat_font
