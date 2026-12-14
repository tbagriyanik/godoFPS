class_name WaterFloater
extends RefCounted

## StaticBody3D nesneler (sandık vb.) için basit yüzdürme:
## XZ'si su içinde ve su yüzeyinin altındaysa yüzeye doğru yumuşakça yükselir,
## hafif dalgalanma (bob) uygulanır. RigidBody3D nesneler kendi
## _physics_process'lerinde buoyancy yapar; bu yardımcı onlar için değildir.

const WATER_LEVEL := -0.35

static func is_in_water(node: Node3D) -> bool:
	var world := node.get_tree().current_scene
	if world == null or not world.has_method("_is_in_water"):
		return false
	return world._is_in_water(node.global_position.x, node.global_position.z)

## float_lift: nesne kökeninin su yüzeyinin ne kadar üstünde duracağı.
## (Örn. sandıkta ~0.25-0.3: gövdenin bir kısmı suya batar.)
static func update(node: Node3D, delta: float, bob_phase: float, float_lift: float) -> void:
	if not is_in_water(node):
		return
	var target_y := WATER_LEVEL + float_lift + sin(Time.get_ticks_msec() / 1000.0 * 1.6 + bob_phase) * 0.02
	# Su içindeyken yüzey hizasına iki yönden de yaklaş: batığı kaldır,
	# yüzeyin üstünde kalanı (kıyıya yakın spawnlanan sandık vb.) indir.
	# Yalnızca su bölgesindeyken çalışır; karadaki nesneye dokunmaz.
	var dy := target_y - node.global_position.y
	if absf(dy) > 0.01:
		node.global_position.y = lerpf(node.global_position.y, target_y, clampf(delta * 3.0, 0.0, 1.0))

## RigidBody3D için dikey yüzdürme: hedefin uzağında hız anında hedefe
## çekilir (hızlı düşen nesne dibe dalıp geç toparlanmasın), yakındayken
## yumuşak bob için lerp kullanılır.
static func update_rigid_vertical(body: RigidBody3D, delta: float, bob_phase: float, float_offset: float, bob_amp: float = 0.03, bob_speed: float = 2.0) -> void:
	var target_y := WATER_LEVEL + float_offset + sin(Time.get_ticks_msec() / 1000.0 * bob_speed + bob_phase) * bob_amp
	var dy := target_y - body.global_position.y
	var desired := clampf(dy * 4.0, -2.4, 2.4)
	if absf(dy) > 0.35:
		body.linear_velocity.y = desired
	else:
		body.linear_velocity.y = lerpf(body.linear_velocity.y, desired, clampf(delta * 6.0, 0.0, 1.0))
