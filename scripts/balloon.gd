extends StaticBody3D
## Panayır balonu: vurulunca patlar, ödül verir, sonra yeniden oluşur.

@export var reward: int = 2
@export var respawn_time: float = 4.0

var _alive := true
var _respawn_left := 0.0
var _mesh: Node3D = null
var _col: CollisionShape3D = null

func _ready() -> void:
	_mesh = get_node_or_null("Mesh")
	_col = get_node_or_null("CollisionShape3D")
	add_to_group("balloons")

func _process(delta: float) -> void:
	if _alive:
		# hafif sallanma
		if _mesh:
			_mesh.position.y = 0.0 + sin(Time.get_ticks_msec() * 0.003 + global_position.x) * 0.05
		return
	_respawn_left -= delta
	if _respawn_left <= 0.0:
		_set_alive(true)

func _set_alive(v: bool) -> void:
	_alive = v
	visible = v
	if _col:
		_col.disabled = not v
	if _mesh:
		_mesh.visible = v

func hit_by_projectile(_hit_pos: Vector3 = Vector3.ZERO) -> void:
	_pop()

func hit_by_stone(_vel: Vector3 = Vector3.ZERO) -> void:
	_pop()

func _pop() -> void:
	if not _alive:
		return
	_set_alive(false)
	_respawn_left = respawn_time
	var world := get_tree().current_scene
	var player := world.get_node_or_null("Player") if world else null
	if player and "money" in player:
		player.money = int(player.money) + reward
		if player.has_method("refresh_hud"):
			player.refresh_hud()
	if world and world.has_method("_show_notice"):
		world._show_notice(LanguageManager.t("balloon.pop") % reward)
	# küçük görsel/ses yoksa sessiz patlama yeter
