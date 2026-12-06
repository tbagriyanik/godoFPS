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
