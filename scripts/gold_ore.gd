extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Maden altın damarı: kazma ile kırılır, +5 ile +10 arası rastgele altın verir.

var mined := false
var _ore_mesh: MeshInstance3D = null

func _ready() -> void:
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.9, 0.9, 0.9)
	col.shape = sh
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.22, 0.22, 0.25)
	rock_mat.roughness = 0.9

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.98, 0.8, 0.18)
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.25
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.9, 0.65, 0.1)
	gold_mat.emission_energy_multiplier = 0.45

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.75, 0.8)
	bm.material = rock_mat
	base.mesh = bm
	base.position = Vector3(0.0, 0.375, 0.0)
	add_child(base)

	_ore_mesh = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.45, 0.45, 0.45)
	gm.material = gold_mat
	_ore_mesh.mesh = gm
	_ore_mesh.position = Vector3(0.12, 0.55, 0.1)
	_ore_mesh.rotation_degrees = Vector3(20, 35, 15)
	add_child(_ore_mesh)

func interact_hint() -> String:
	if mined:
		return ""
	return "⛏️ Altın Kaz (+5..+10)"

func interact_with_player(player: Node) -> void:
	if mined or player == null:
		return
	mined = true
	var amount := randi_range(5, 10)
	if "money" in player:
		player.money = int(player.money) + amount
	var w := get_parent()
	if w and w.has_method("add_mined_gold"):
		w.add_mined_gold(amount)
	if player.has_method("_show_toast"):
		player._show_toast(_tr("gold.mined") % amount)
	if player.has_method("_update_bag_ui"):
		player._update_bag_ui()
	SFX.play_2d(SFX.make_craft_sound())
	# Kazma geri bildirimi: uçan "+N", altın kıvılcımları, toz, kısa hit-stop
	# ve ekran parlaması — kırma anı "doyurucu" olsun.
	var popup_pos := global_position + Vector3(0.0, 1.15, 0.0)
	if player.has_method("_show_floating_text"):
		player._show_floating_text("+%d 🪙" % amount, popup_pos, Color(1.0, 0.86, 0.28), 26)
	if player.has_method("_impact_freeze"):
		player._impact_freeze(0.3, 0.05)
	if "hud" in player and player.hud:
		player.hud.flash_screen(Color(1.0, 0.85, 0.3), 0.14, 0.28)
	SFX.spawn_sparkle_particles(popup_pos, Color(1.0, 0.83, 0.2), 22)
	SFX.spawn_dust_particles(global_position + Vector3(0.0, 0.45, 0.0))
	queue_free()
