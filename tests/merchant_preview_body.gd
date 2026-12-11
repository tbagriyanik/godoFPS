extends "res://scripts/merchant.gd"
## Önizleme amaçlı tüccar: sabit bir hedefe doğru yürür (test sahnesi için).

func _pick_target() -> void:
	_target = Vector3(0.0, 0.0, 5.0)
