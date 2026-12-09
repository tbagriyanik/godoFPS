extends StaticBody3D
## Okunabilir hikâye notu: dünyaya serpilmiş parşömen/tablet.
## [E] ile NpcDialog açılır; ilk okunuşta dünyaya bonus puan yazılır.
## world_gen._spawn_lore_notes note_id / note_title_key / note_text_key atar.

var note_id := ""
var note_title_key := ""
var note_text_key := ""

func _tr(key: String) -> String:
	return LanguageManager.t(key)

func _ready() -> void:
	add_to_group("lore_note")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.38, 0.26, 0.15)
	wood.roughness = 0.9
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.92, 0.86, 0.68)
	paper.roughness = 0.95

	# Ayak direği
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.09, 1.05, 0.09)
	pm.material = wood
	post.mesh = pm
	post.position.y = 0.52
	add_child(post)

	# Hafif eğik parşömen tabla
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.42, 0.05)
	bm.material = paper
	board.mesh = bm
	board.position = Vector3(0.0, 1.18, 0.0)
	board.rotation.z = deg_to_rad(-4.0)
	board.rotation.x = deg_to_rad(-8.0)
	add_child(board)

	# Tabla yüzeyine yapışık "Not" yazısı (eğimi tabla ile aynıdır)
	var label := Label3D.new()
	label.text = _tr("lore.label")
	label.pixel_size = 0.004
	label.font_size = 48
	label.outline_size = 8
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.width = 0.5
	label.no_depth_test = true
	label.double_sided = false
	label.position = Vector3(0.0, 0.0, 0.028)
	board.add_child(label)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(0.6, 1.4, 0.3)
	col.shape = cs
	col.position.y = 0.7
	add_child(col)

func interact_hint() -> String:
	return _tr("hint.lore")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var w := get_parent()
	var dlg: Node = w.get_node_or_null("NpcDialog") if w else null
	if dlg and dlg.has_method("open"):
		dlg.open(player, self, _tr("lore." + note_title_key), _tr("lore." + note_text_key), [])
	if w and w.has_method("_lore_note_read"):
		w._lore_note_read(note_id)
