extends RigidBody3D
## Su yüzeyine değen mermi/nesne için tek seferlik dalga tetikler.
## weapon_system tarafından ok ve taşa set_script ile takılır; hızlı
## nesneler 0.45 sn'lik ripple örnekleme aralığını aştığı için değme
## anında doğrudan world_builder'a bildirir.

const WATER_LEVEL := -0.35
## Merkez bu yüksekliğe inince nesne su yüzeyine değmiş sayılır
## (ok/taşın çarpışma yarıçapı + görsel payı).
const TOUCH_LIFT := 0.12
var _splashed := false

func drop_from_body(world: Node) -> void:
	if is_queued_for_deletion() or not is_instance_valid(world) or world.is_queued_for_deletion():
		return
	if get_parent() != world:
		reparent(world, true)
	if has_meta("stuck_collision_layer"):
		collision_layer = get_meta("stuck_collision_layer")
		collision_mask = get_meta("stuck_collision_mask")
		remove_meta("stuck_collision_layer")
		remove_meta("stuck_collision_mask")
	gravity_scale = 1.0
	freeze = false
	sleeping = false

func _physics_process(_delta: float) -> void:
	if _splashed or global_position.y > WATER_LEVEL + TOUCH_LIFT:
		return
	var world := get_parent()
	if world == null:
		return
	# Yalnızca gerçekten su üstündeyken yak; karada/boşlukta harcanmasın.
	if not (world.has_method("_is_in_water") and world._is_in_water(global_position.x, global_position.z)):
		return
	if world.has_method("_spawn_water_ripple"):
		world._spawn_water_ripple(global_position, 1.0)
	_splashed = true
