extends SceneTree
func _init():
	var s = load("res://scripts/world_gen.gd")
	print("SCRIPT=", s)
	if s:
		var o = s.new()
		print("HAS_HEIGHT=", o.has_method("_get_height"))
	quit()
