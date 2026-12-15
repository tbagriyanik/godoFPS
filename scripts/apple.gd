extends StaticBody3D
## Elma: toplanabilir kirmizi meyve. E ile toplanir.

func _ready() -> void:
	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.35
	col.shape = cs
	add_child(col)
	# Düşük poli GLB elma modeli (poly.pizza / Quaternius CC0)
	var vis := NatureModels.instantiate("AppleGreen.glb", true)
	if vis:
		NatureModels.fit_height(vis, 0.22)
		vis.position.y = NatureModels.ground_lift(vis)
		add_child(vis)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.12, 0.1)
		mat.roughness = 0.5
		sm.material = mat
		mi.mesh = sm
		mi.position.y = 0.2
		add_child(mi)

func interact_hint() -> String:
	return LanguageManager.t("hint.apple")

func interact_with_player(player: Node) -> void:
	if player and player.has_method("collect_apple") and not player.collect_apple(1):
		return
	queue_free()
