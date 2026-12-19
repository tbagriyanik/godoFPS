extends StaticBody3D
## Şehir hastanesi: E ile diyalog açar; küçük bir ücret karşılığında
## can, açlık ve susuzluğu tamamen yeniler. Görseli kendi kurar.

const SFX := preload("res://scripts/sfx.gd")
const HEAL_COST := 20

func _ready() -> void:
	add_to_group("water_ripple_objects")
	_build_visual()

func interact_hint() -> String:
	return LanguageManager.t("hint.city_hospital")

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var dlg := get_node_or_null("../NpcDialog")
	if dlg and dlg.has_method("open"):
		var options: Array = [
			{"text": LanguageManager.t("hospital.heal") % HEAL_COST, "after_close": _heal.bind(player)},
		]
		dlg.open(player, self, LanguageManager.t("city.hospital"), LanguageManager.t("hospital.greet"), options)
		return
	_heal(player)

func _heal(player: Node) -> void:
	var fee: int = mini(HEAL_COST, maxi(int(player.money), 0))
	player.money = int(player.money) - fee
	player.health = 100.0
	player.hunger = 100.0
	player.thirst = 100.0
	for bar_name in ["health_bar", "hunger_bar", "thirst_bar"]:
		var bar = player.get(bar_name)
		if bar:
			bar.value = 100.0
	if player.has_method("refresh_hud"):
		player.refresh_hud()
	player._show_toast(LanguageManager.t("hospital.healed") % fee)
	SFX.play_2d(SFX.make_coin_sound())

func _mat(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _box(parent: Node, box_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = box_name
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance

func _build_visual() -> void:
	var wall_mat := _mat(Color(0.92, 0.93, 0.95), 0.7)
	var trim_mat := _mat(Color(0.55, 0.58, 0.62), 0.5)
	var glass_mat := _mat(Color(0.35, 0.6, 0.75, 0.5), 0.2)
	var red_mat := _mat(Color(0.85, 0.08, 0.08), 0.4)
	var white_mat := _mat(Color(0.98, 0.98, 0.98), 0.5)
	var size := Vector3(7.0, 5.0, 6.0)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position.y = size.y * 0.5
	add_child(collision)

	# Ana bina (kapı +Z yüzünde).
	_box(self, "HospitalBody", size, Vector3(0.0, size.y * 0.5, 0.0), wall_mat)
	_box(self, "HospitalBase", Vector3(7.4, 0.4, 6.4), Vector3(0.0, 0.2, 0.0), trim_mat)
	_box(self, "HospitalRoof", Vector3(7.6, 0.3, 6.6), Vector3(0.0, size.y + 0.15, 0.0), trim_mat)

	# Kapı ve yanındaki vitrin.
	_box(self, "HospitalDoor", Vector3(1.1, 2.3, 0.12), Vector3(-0.6, 1.15, 3.02), trim_mat)
	_box(self, "HospitalDoorPanel", Vector3(0.8, 1.9, 0.08), Vector3(-0.6, 1.05, 3.1), _mat(Color(0.3, 0.45, 0.55), 0.4))
	_box(self, "HospitalWindow", Vector3(1.6, 1.4, 0.12), Vector3(1.6, 1.8, 3.02), glass_mat)
	_box(self, "HospitalWindow2", Vector3(1.4, 1.2, 0.12), Vector3(-2.4, 1.7, 3.02), glass_mat)

	# Kırmızı haç tabelası (cephe üstü).
	_box(self, "CrossV", Vector3(0.7, 1.9, 0.14), Vector3(0.0, 4.0, 3.1), red_mat)
	_box(self, "CrossH", Vector3(1.5, 0.7, 0.14), Vector3(0.0, 4.0, 3.12), white_mat)

	var sign := Label3D.new()
	sign.text = LanguageManager.t("city.hospital")
	sign.position = Vector3(0.0, 4.75, 3.2)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 30
	sign.modulate = Color(0.95, 0.3, 0.3)
	sign.outline_size = 8
	add_child(sign)
