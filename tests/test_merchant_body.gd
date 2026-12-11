extends "res://scripts/merchant.gd"
## Test amaçlı tüccar: fizik karesinde ayak konumlarını ölçer.
## Gövde hareketi ve animasyon aynı fizik karesinde olduğu için ölçüm
## sahte "kayma" üretmez.

signal measured(foot_world: Array, cycle: float)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var c: float = _walk_distance / STEP_CYCLE_DISTANCE
	c = c - floor(c)
	var arr: Array = []
	for f in _feet:
		arr.append((f as Node3D).global_position)
	measured.emit(arr, c)
