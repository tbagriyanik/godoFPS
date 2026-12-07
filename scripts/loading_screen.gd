extends CanvasLayer
func _tr(key: String) -> String:
	return LanguageManager.t(key)

## İlk açılışta gösterilen yükleme ekranı. Kaynaklar arka planda yüklenir,
## ilerleme çubuğu dolduğunda ana menüye geçiş yapar.

@onready var bg: ColorRect = $Bg
@onready var panel: PanelContainer = $Panel
@onready var progress_bar: ProgressBar = $Panel/ProgressBar
@onready var status_label: Label = $Panel/StatusLabel
@onready var title_label: Label = $Panel/TitleLabel

var _complete: bool = false
var _menu_node: Node = null
var save_path := "user://save.cfg"

# Simüle edilen yükleme aşamaları (ad, süre)
var _stages: Array[Dictionary] = [
	{"name": "İçerik yükleniyor...", "duration": 0.8},
	{"name": "Arazi hazırlanıyor...", "duration": 0.8},
	{"name": "NPC'ler ve görevler başlatılıyor...", "duration": 0.7},
	{"name": "Ses ve efektler yükleniyor...", "duration": 0.6},
	{"name": "Hazırlanıyor...", "duration": 0.4},
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu_node = get_node_or_null("../Menu")

	# İlk açılışta (save.cfg yoksa) loading ekranını göster; aksi halde direkt menüye geç
	var first_launch := not FileAccess.file_exists(save_path)
	if not first_launch:
		visible = false
		if _menu_node:
			_menu_node.visible = true
			_menu_node._open_menu()
		return

	visible = true
	if _menu_node:
		_menu_node.visible = false

	# Panel ortalama
	var size: Vector2 = get_viewport().get_rect().size
	panel.size = Vector2(400, 220)
	panel.position = (size - panel.size) / 2

	progress_bar.max = _stages.size()
	progress_bar.value = 0
	progress_bar.show_percentage = false

	bg.color = Color(0.05, 0.07, 0.1, 0.95)

	title_label.text = _tr("loading.title")
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.modulate = Color(1, 1, 1, 1)

	status_label.text = _stages[0]["name"]
	status_label.add_theme_font_size_override("font_size", 14)

	var tween := create_tween()
	tween.tween_property(progress_bar, "value", 1.0, _stages[0]["duration"])
	tween.tween_callback(func() -> void:
		status_label.text = _stages[1]["name"]
	)
	tween.tween_property(progress_bar, "value", 2.0, _stages[1]["duration"])
	tween.tween_callback(func() -> void:
		status_label.text = _stages[2]["name"]
	)
	tween.tween_property(progress_bar, "value", 3.0, _stages[2]["duration"])
	tween.tween_callback(func() -> void:
		status_label.text = _stages[3]["name"]
	)
	tween.tween_property(progress_bar, "value", 4.0, _stages[3]["duration"])
	tween.tween_callback(func() -> void:
		status_label.text = _stages[4]["name"]
	)
	tween.tween_property(progress_bar, "value", 5.0, _stages[4]["duration"])
	tween.tween_callback(func() -> void:
		_finish_loading()
	)

func _finish_loading() -> void:
	_complete = true
	status_label.text = _tr("loading.ready")
	var tween := create_tween()
	tween.tween_property(bg, "color:a", 0.0, 0.6)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func() -> void:
		visible = false
		if _menu_node:
			_menu_node.visible = true
			_menu_node._open_menu()
	)
