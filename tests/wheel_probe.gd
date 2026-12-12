extends SceneTree

func _init() -> void:
	var w := Node3D.new()
	w.rotation.z = PI * 0.5
	var axle_before: Vector3 = (w.transform.basis * Vector3(0, 1, 0)).normalized()
	print("axle before: ", axle_before)
	for i in 6:
		w.rotate_object_local(Vector3(0, 1, 0), 0.6)
		print("  step ", i, " axle=", (w.transform.basis * Vector3(0, 1, 0)).normalized())
	print("axle after: ", (w.transform.basis * Vector3(0, 1, 0)).normalized())
	# Eski hatalı davranış karşılaştırması
	var bad := Node3D.new()
	bad.rotation.z = PI * 0.5
	bad.rotate_y(0.6)
	print("old rotate_y axle: ", (bad.transform.basis * Vector3(0, 1, 0)).normalized())
	quit()
