extends Node3D
## Tüccar yürüyüş animasyonunun görsel önizlemesi: pencere açık çalıştırılır,
## yürüyüş döngüsünden farklı anlarda ekran görüntüleri PNG olarak kaydedilir.

const Body := preload("res://tests/merchant_preview_body.gd")

var _frame := 0

func _ready() -> void:
	# Zemin düzlemi: ayakların zemine oturup oturmadığı görülsün.
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(20.0, 20.0)
	ground.mesh = gm
	ground.name = "Ground"
	add_child(ground)

	var m := Body.new()
	m.name = "Merchant"
	add_child(m)
	m.global_position = Vector3.ZERO
	m._world = self

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	light.light_energy = 1.3
	add_child(light)

	var cam := Camera3D.new()
	add_child(cam)
	# Yandan görünüm: adım uzunluğu ve taban teması net görünsün.
	cam.position = Vector3(3.6, 1.15, 0.6)
	cam.look_at(Vector3(0.0, 0.85, 0.6))

	await _capture()

func _capture() -> void:
	var shots := [10, 22, 34, 46]
	for n in shots:
		while _frame < n:
			await get_tree().process_frame
			_frame += 1
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://tests/merchant_preview_%d.png" % n)
		print("ONIZLEME KAYDEDILDI %d" % n)
	get_tree().quit()
