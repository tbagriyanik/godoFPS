extends SceneTree

const AnimalScript := preload("res://scripts/animal.gd")
const ArrowScript := preload("res://scripts/water_entry_ripple.gd")
const Weapons := preload("res://scripts/player/weapon_system.gd")

class PickupPlayer extends Node3D:
	var _arrow_pickup_cooldown := 0.0
	var pickup_radius := 2.0
	var arrow_count := 0
	var bolt_count := 0
	var has_room := true

	func _has_bag_room(_item: String, _amount: int) -> bool:
		return has_room

	func collect_arrow_reward(amount: int) -> bool:
		arrow_count += amount
		return true

	func collect_bolt_reward(amount: int) -> bool:
		bolt_count += amount
		return true

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _arrow(world: Node3D, position: Vector3, bolt: bool) -> RigidBody3D:
	var arrow := RigidBody3D.new()
	arrow.set_script(ArrowScript)
	arrow.freeze = true
	arrow.add_to_group("stuck_arrow")
	if bolt:
		arrow.set_meta("is_bolt", true)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	(shape.shape as SphereShape3D).radius = 0.05
	arrow.add_child(shape)
	world.add_child(arrow)
	arrow.global_position = position
	return arrow

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)

	var player := PickupPlayer.new()
	world.add_child(player)
	var weapons := Weapons.new(player)
	var animal := CharacterBody3D.new()
	animal.set_script(AnimalScript)
	world.add_child(animal)
	animal.global_position = Vector3(0, 2, 0)
	animal.set_physics_process(false)
	animal.predator_hp = 2

	var old_bolt := _arrow(world, Vector3(0, 3, 0), true)
	old_bolt.collision_layer = 4
	old_bolt.collision_mask = 5
	animal.hit_by_projectile(old_bolt.global_position)
	weapons._stick_arrow_to_body(old_bolt, animal, old_bolt.global_transform)
	_check(not animal.is_queued_for_deletion() and old_bolt.get_parent() == animal and old_bolt.freeze, "Non-lethal bolt should stay attached")
	var killing_arrow := _arrow(world, Vector3(0.5, 3, 0), false)
	animal.hit_by_projectile(killing_arrow.global_position)
	weapons.call_deferred("_stick_arrow_to_body", killing_arrow, animal, killing_arrow.global_transform)
	await process_frame
	await process_frame

	_check(not is_instance_valid(animal), "Animal should disappear")
	_check(is_instance_valid(old_bolt) and old_bolt.get_parent() == world, "Previously embedded bolt should survive")
	_check(is_instance_valid(killing_arrow) and killing_arrow.get_parent() == world, "Killing arrow should survive")
	if is_instance_valid(old_bolt) and is_instance_valid(killing_arrow):
		_check(not old_bolt.freeze and not killing_arrow.freeze, "Both projectiles should fall")
		_check(old_bolt.collision_layer == 4 and old_bolt.collision_mask == 5, "Bolt collision should be restored")
		_check(old_bolt.has_meta("is_bolt") and not killing_arrow.has_meta("is_bolt"), "Projectile types should be preserved")
		_check(old_bolt.is_in_group("stuck_arrow") and killing_arrow.is_in_group("stuck_arrow"), "Projectiles should remain collectible")
		await create_timer(1.5).timeout
		_check(old_bolt.global_position.y < 0.3 and old_bolt.global_position.y > -0.1, "Bolt should land on the floor")
		_check(killing_arrow.global_position.y < 0.3 and killing_arrow.global_position.y > -0.1, "Arrow should land on the floor")
		player.global_position = old_bolt.global_position
		player.has_room = false
		weapons._pickup_stuck_arrows(1.0)
		_check(not old_bolt.is_queued_for_deletion() and player.bolt_count == 0, "Full bag should leave the bolt on the ground")
		player.has_room = true
		weapons._pickup_stuck_arrows(1.0)
		await create_timer(0.25).timeout
		player.global_position = killing_arrow.global_position
		weapons._pickup_stuck_arrows(1.0)
		_check(player.bolt_count == 1 and player.arrow_count == 1, "Pickup should restore one bolt and one arrow (got %d bolts, %d arrows)" % [player.bolt_count, player.arrow_count])

	world.queue_free()
	if failures.is_empty():
		print("ANIMAL ARROW DROP PASSED")
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL: ", failure)
		quit(1)
