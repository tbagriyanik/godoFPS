extends StaticBody3D
## Çiftlik çit kapısı: [E] ile açılır/kapanır.

var is_open := false
var _target_yaw := 0.0

func _ready() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.34, 0.18)
	wood.roughness = 0.85

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.16, 1.0, 1.9)
	col.shape = sh
	col.position = Vector3(0.0, 0.5, 0.95)
	add_child(col)

	for ry in [0.42, 0.82]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.12, 0.12, 1.9)
		rm.material = wood
		rail.mesh = rm
		rail.position = Vector3(0.0, ry, 0.95)
		add_child(rail)

	for pz in [0.1, 1.8]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 0.95, 0.14)
		pm.material = wood
		post.mesh = pm
		post.position = Vector3(0.0, 0.48, pz)
		add_child(post)

func _process(delta: float) -> void:
	rotation_degrees.y = lerpf(rotation_degrees.y, _target_yaw, minf(1.0, delta * 10.0))

func interact_hint() -> String:
	var tr := LanguageManager.lang == "tr"
	if is_open:
		return "[E] 🚪 Kapıyı Kapat" if tr else "[E] 🚪 Close Gate"
	return "[E] 🚪 Kapıyı Aç" if tr else "[E] 🚪 Open Gate"

func interact_with_player(_player: Node) -> void:
	is_open = not is_open
	_target_yaw = -90.0 if is_open else 0.0
	SFX.play_2d(SFX.make_ui_click_sound())
