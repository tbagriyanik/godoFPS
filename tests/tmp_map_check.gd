extends Node
## Harita/minimap işaret toplama duman testi: _collect_markers hatasız mı?

func _ready() -> void:
	await get_tree().process_frame
	var script: GDScript = load("res://scripts/world_gen.gd")
	var w: Node = script.new()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	var fail := 0
	var map_ui := w.get_node_or_null("MapUI")
	if map_ui == null:
		print("FAIL MapUI yok")
		fail += 1
	else:
		map_ui._collect_markers()
		print("PASS MapUI collect (%d marker)" % map_ui._markers.size())
		# Çizim yolunu da çalıştır
		if map_ui._canvas:
			map_ui._canvas._draw()
			print("PASS MapCanvas draw")
	var layer := w.get_node_or_null("MinimapLayer")
	if layer:
		var mm = layer.get_node_or_null("Minimap")
		if mm:
			mm._collect_markers()
			print("PASS Minimap collect (%d marker)" % mm._markers.size())
			mm.size = Vector2(140, 140)
			mm._draw()
			print("PASS Minimap draw")
		else:
			print("FAIL Minimap yok")
			fail += 1
	print("FAILURES: %d" % fail)
	w.queue_free()
	get_tree().quit(1 if fail > 0 else 0)
