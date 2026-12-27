extends CanvasLayer
func _tr(key: String) -> String:
	return LanguageManager.t(key)

## İlk açılışta gösterilen yükleme ekranı. Shader ve komut dosyaları gibi
## ağır kaynaklar arka planda önceden yüklenir, ilerleme çubuğu dolduğunda
## ana menüye geçiş yapar.

@onready var bg: ColorRect = $Bg
@onready var panel: PanelContainer = $Panel
@onready var progress_bar: ProgressBar = $Panel/ProgressBar
@onready var status_label: Label = $Panel/StatusLabel
@onready var title_label: Label = $Panel/TitleLabel

var _complete: bool = false
var _menu_node: Node = null
var _waiting_world := false
var save_path := "user://save.cfg"

# Yükleme aşamaları: shader'lar önceden derlenir (isabetli ilk kare için),
# çubuk ise dünya kurulumunun gerçek ilerlemesini (GameSession.world_load_progress)
# gösterir.
var _stages: Array[Dictionary] = [
	{"name": "loading.stage.content", "res": "res://shaders/rock_improved.gdshader"},
	{"name": "loading.stage.terrain", "res": "res://shaders/bark_improved.gdshader"},
	{"name": "loading.stage.npcs", "res": "res://shaders/foliage_improved.gdshader"},
	{"name": "loading.stage.audio", "res": "res://shaders/wind_vegetation_improved.gdshader"},
	{"name": "loading.stage.final", "res": "res://shaders/roof_tiles.gdshader"},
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
	var size: Vector2 = get_viewport().get_visible_rect().size
	panel.size = Vector2(400, 220)
	panel.position = (size - panel.size) / 2

	progress_bar.max_value = 100.0
	progress_bar.value = 0
	progress_bar.show_percentage = false

	bg.color = Color(0.05, 0.07, 0.1, 0.95)

	title_label.text = _tr("loading.title") % LanguageManager.GAME_VERSION
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.modulate = Color(1, 1, 1, 1)

	status_label.text = _tr(str(_stages[0]["name"]))
	status_label.add_theme_font_size_override("font_size", 14)

	_run_stages()

## Yükleme aşamalarını gerçekten çalıştırır. Eski sürüm her aşamaya yapay
## 0.15 sn tween gecikmesi ekliyordu; artık aşamalar arasında yalnızca bir
## kare beklenir, böylece yükleme süresi kısalır ve çubuk gerçek işi yansıtır.
func _run_stages() -> void:
	for i in _stages.size():
		if _complete:
			return
		status_label.text = _tr(str(_stages[i]["name"]))
		var res_path: String = _stages[i]["res"]
		var res := load(res_path)
		if res == null:
			push_warning("LoadingScreen: kaynak yüklenemedi: " + res_path)
		await get_tree().process_frame
	if _complete:
		return
	# Bar dolsa bile dünya kurulumu (world_gen._ready) bitene kadar
	# "Hazırlanıyor"da kal.
	_wait_world_then_finish()

func _process(_delta: float) -> void:
	if _complete or not visible:
		return
	var session := get_node_or_null("/root/GameSession")
	if session == null:
		return
	# Çubuk gerçek dünya kurulumu ilerlemesini gösterir. Aşamalar bittiğinde
	# %90'a kadar doludur; son %10 "Hazır!" anına ayrılır.
	var world_p := clampf(float(session.get("world_load_progress")), 0.0, 1.0)
	progress_bar.value = maxf(progress_bar.value, world_p * 90.0)
	if not _waiting_world:
		return
	if session.get("world_ready") == true:
		_waiting_world = false
		_finish_loading()

func _wait_world_then_finish() -> void:
	_waiting_world = true
	status_label.text = _tr("loading.stage.final")

func _finish_loading() -> void:
	_complete = true
	progress_bar.value = 100.0
	status_label.text = _tr("loading.ready")
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(bg, "color:a", 0.0, 0.28)
	tween.tween_property(panel, "modulate:a", 0.0, 0.28)
	tween.chain().tween_callback(func() -> void:
		visible = false
		if _menu_node:
			_menu_node.visible = true
			_menu_node._open_menu()
	)
