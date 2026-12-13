extends StaticBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Tarla: ek, büyüt, hasat et.

@export var crop_type: String = "potato" # "potato" | "corn"
@export var grow_time: float = 45.0

var _state: String = "empty" # empty | growing | ready
var _growth: float = 0.0
var _plant: Node3D = null
var _vis_timer: float = 0.0

func _ready() -> void:
	add_to_group("farm_plots")
	_update_visual()

func _process(delta: float) -> void:
	if _state != "growing":
		return
	_growth += delta
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 1.0
		_update_growth_visual()
	if _growth >= grow_time:
		_state = "ready"
		_growth = grow_time
		_update_growth_visual()

func interact_hint() -> String:
	match _state:
		"empty":
			return _tr("farm.hint.plant") % _tr("farm.crop.potato" if crop_type == "potato" else "farm.crop.corn")
		"growing":
			return _tr("farm.hint.growing") % int((_growth / maxf(grow_time, 0.01)) * 100.0)
		"ready":
			return _tr("farm.hint.harvest")
	return ""

func interact_with_player(player: Node) -> void:
	if player == null:
		return
	var world := get_tree().current_scene
	if _state == "empty":
		_state = "growing"
		_growth = 0.0
		_update_visual()
		_request_save()
		if world and world.has_method("_show_notice"):
			world._show_notice(_tr("farm.planted") % _tr("farm.crop.potato" if crop_type == "potato" else "farm.crop.corn"))
		return
	if _state == "ready":
		var amount := 2
		if crop_type == "potato":
			player.potato_count = int(player.get("potato_count")) + amount
		else:
			player.corn_count = int(player.get("corn_count")) + amount
		if player.has_method("refresh_hud"):
			player.refresh_hud()
		# Hasat edildiğinde aynı anda tohum olarak tekrar ekle (iki kez E basılmasına gerek yok)
		_state = "growing"
		_growth = 0.0
		_update_visual()
		_request_save()
		if world and world.has_method("report_event"):
			world.report_event("harvest")
		if world and world.has_method("_show_notice"):
			world._show_notice(_tr("farm.harvested") % [_tr("farm.crop.potato" if crop_type == "potato" else "farm.crop.corn"), amount])

## Ekim/hasat gibi kalıcı değişikliklerde kaydı hemen tazele ki harita
## yeniden yüklenirse son durum geri gelsin.
func _request_save() -> void:
	var world := get_tree().current_scene
	if world == null:
		return
	var menu := world.get_node_or_null("Menu")
	if menu and menu.has_method("_save_all"):
		menu.call_deferred("_save_all")

func auto_collect(player: Node) -> void:
	if _state != "ready" or player == null:
		return
	if crop_type == "potato":
		if not player._has_bag_room("potato_count", 2):
			return
	else:
		if not player._has_bag_room("corn_count", 2):
			return
	interact_with_player(player)

func can_be_eaten_by_animal() -> bool:
	return _state in ["growing", "ready"]

func consume_by_animal() -> void:
	if _state == "empty":
		return
	_state = "empty"
	_growth = 0.0
	_update_visual()
	_request_save()

## Tarla durumunun kaydedilecek tek temsili. Harita yeniden oluşturulurken
## düğüm adından eşleştirilir; bu yüzden konuma bağlı kırılgan kayıt gerekmez.
func get_save_state() -> Dictionary:
	return {
		"crop_type": crop_type,
		"state": _state,
		"growth": _growth,
	}

func apply_save_state(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	crop_type = str(saved.get("crop_type", crop_type))
	_state = str(saved.get("state", "empty"))
	if _state not in ["empty", "growing", "ready"]:
		_state = "empty"
	_growth = clampf(float(saved.get("growth", 0.0)), 0.0, grow_time)
	if _state == "ready":
		_growth = grow_time
	_update_visual()

func advance_growth(seconds: float) -> void:
	if _state != "growing":
		return
	_growth += maxf(seconds, 0.0)
	if _growth >= grow_time:
		_state = "ready"
		_growth = grow_time
	_update_growth_visual()

func _update_visual() -> void:
	if _plant:
		_plant.queue_free()
		_plant = null
	if _state == "empty":
		return
	_plant = Node3D.new()
	_plant.name = "Plant"
	add_child(_plant)
	_update_growth_visual()

func _update_growth_visual() -> void:
	if _plant == null:
		return
	# yeniden basit kur
	for c in _plant.get_children():
		c.queue_free()
	var t := clampf(_growth / maxf(grow_time, 0.01), 0.0, 1.0)
	if _state == "ready":
		t = 1.0
	var stem_h := lerpf(0.15, 0.8 if crop_type == "corn" else 0.35, t)
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.2, 0.55, 0.2)
	stem_mat.roughness = 0.9
	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.03
	sm.bottom_radius = 0.05
	sm.height = stem_h
	sm.material = stem_mat
	stem.mesh = sm
	stem.position = Vector3(0.0, 0.1 + stem_h * 0.5, 0.0)
	_plant.add_child(stem)

	if crop_type == "corn":
		# yapraklar
		for i in 2:
			var leaf := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.08, 0.02, 0.35 + t * 0.25)
			lm.material = stem_mat
			leaf.mesh = lm
			leaf.position = Vector3(0.08 * (1 if i == 0 else -1), 0.1 + stem_h * 0.6, 0.0)
			leaf.rotation.z = -0.6 if i == 0 else 0.6
			_plant.add_child(leaf)
		if t > 0.6:
			var cob := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.08
			cm.height = 0.28
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.95, 0.85, 0.2)
			cmat.roughness = 0.8
			cm.material = cmat
			cob.mesh = cm
			cob.position = Vector3(0.08, 0.1 + stem_h * 0.65, 0.0)
			cob.scale = Vector3(0.8, 1.2, 0.8)
			_plant.add_child(cob)
	else:
		# patates yaprakları
		for i in 3:
			var leaf := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.09 + t * 0.05
			lm.height = (0.09 + t * 0.05) * 2.0
			lm.material = stem_mat
			leaf.mesh = lm
			leaf.position = Vector3((i - 1) * 0.1, 0.12 + stem_h + 0.05, (1 - abs(i - 1)) * 0.05)
			leaf.scale = Vector3(1.0, 0.5, 1.0)
			_plant.add_child(leaf)
		if _state == "ready":
			var bulb := MeshInstance3D.new()
			var bmm := SphereMesh.new()
			bmm.radius = 0.09
			bmm.height = 0.14
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.78, 0.62, 0.38)
			bmm.material = bmat
			bulb.mesh = bmm
			bulb.position = Vector3(0.0, 0.06, 0.0)
			_plant.add_child(bulb)
