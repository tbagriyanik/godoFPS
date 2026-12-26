extends StaticBody3D
## Kaya düğümü: görsel MultiMesh içindeki kendi örneğini taşır.
## E ile toplanınca taş verir, örneği gizler ve çarpışmasını kaldırır.

var _mm: MultiMesh = null
var _index := -1

func set_highlighted(value: bool) -> void:
	if _mm == null or _index < 0 or not _mm.use_colors:
		return
	_mm.set_instance_color(_index, Color(1.22, 1.48, 1.72) if value else Color.WHITE)

func setup(mm: MultiMesh, index: int) -> void:
	_mm = mm
	_index = index

func interact_hint() -> String:
	return LanguageManager.t("hint.wood")

func interact_with_player(player: CharacterBody3D) -> void:
	if _mm == null or _index < 0:
		return
	if player.has_method("collect_stone"):
		player.collect_stone(1)
	_mm.set_instance_transform(_index, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_mm = null
	_index = -1
	for child in get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)
