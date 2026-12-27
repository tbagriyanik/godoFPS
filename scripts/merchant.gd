extends CharacterBody3D
func _tr(key: String) -> String:
	return LanguageManager.t(key)
## Gezgin tüccar: gündüzleri haritada yürüyerek/koşarak dolaşır, ışınlanmaz.
## Gece olduğu yerde gizlenir, sabah aynı noktadan yola devam eder.
## Oyuncu [E] ile ticaret arayüzünü açar.

const NpcModels := preload("res://scripts/npc_models.gd")
const NpcLocomotion := preload("res://scripts/npc_locomotion.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
var speed := 2.1
var _target := Vector3.ZERO
var _heading := 0.0
var _move_speed := 0.0
var _retarget_timer := 0.0
var _hidden_timer := 0.0
var _is_hidden := false
var _rng := RandomNumberGenerator.new()
var _world: Node = null
var _visual: Node3D = null
var _model: Node3D = null
var _current_anim := ""
var _alert_timer := 0.0
var _alert_label: Label3D = null
var _chat_idx := 0
var _last_safe_position := Vector3.ZERO
var _dialogue_action: String = ""
var _stuck_timer := 0.0
var _hop_offset := 0.0
var _hop_vy := 0.0
var _stuck_clock := 0.0
var _hazard_exit := Vector3.ZERO
var _has_hazard_exit := false
var _hazard_stuck_timer := 0.0

const NPC_ALERT_TIME := 20.0
## Bir tam adım döngüsünde (sol + sağ adım) kat edilen mesafe (metre).
## Adım ritmi hızdan bağımsız değil, bu mesafeden türetilir: yürüme hızı
## 2.1 m/s ve döngü 1.3 m ise bir adım ~0.65 m, adım frekansı ~3.2 adım/sn olur.
const STEP_CYCLE_DISTANCE := 1.3
## Adım döngüsünün zemine basışa (stance) ayrılan kısmı (0..1).
const STEP_STANCE_FRACTION := 0.55

func _ready() -> void:
	add_to_group("merchant")
	add_to_group("water_ripple_objects")
	collision_mask = 0
	_rng.randomize()
	_world = get_parent()
	_build_visual()
	_setup_npc_alert()
	_heading = rotation.y
	_last_safe_position = global_position
	_pick_target()

func _world_night() -> bool:
	return _world != null and "time_of_day" in _world \
		and sin((_world.time_of_day - 0.25) * TAU) < -0.02

func _pick_target() -> void:
	# Nehir/göl içine hedef seçilmesini engelle; rastgele konum üreticisi
	# suya denk gelse bile birkaç alternatif dene.
	for _attempt in 16:
		var candidate := global_position + Vector3(_rng.randf_range(-12.0, 12.0), 0.0, _rng.randf_range(-12.0, 12.0))
		if _world and _world.has_method("_random_trail_point") and _rng.randf() < 0.75:
			# Tacir çoğunlukla toprak yol izlerinde yürür
			candidate = _world._random_trail_point(_rng)
		elif _world and _world.has_method("_random_pos"):
			candidate = _world._random_pos(_rng)
		if not _is_unsafe_point(candidate):
			# Ağacın/duvarın içi gibi engelli noktalara ışınlanma
			if _world and _world.has_method("_npc_point_blocked") and _world._npc_point_blocked(candidate, 0.45, get_rid()):
				continue
			_target = candidate
			return
	_target = _last_safe_position

func _is_water_point(point: Vector3) -> bool:
	return _world != null and _world.has_method("_is_in_water") and _world._is_in_water(point.x, point.z)

func _is_farm_point(point: Vector3) -> bool:
	# Çitin kendisi ince olduğundan NPC gövdesi çite yaklaşmadan önce de
	# alanı engelli say; aksi hâlde hedefler çitin hemen dışına düşebilir.
	return _world != null and _world.has_method("_is_in_farm_area") and _world._is_in_farm_area(point.x, point.z, 1.25)

func _is_bridge_point(point: Vector3) -> bool:
	return _world != null and _world.has_method("_is_on_bridge") and _world._is_on_bridge(point.x, point.z)

func _is_fire_point(point: Vector3) -> bool:
	for fire in GroupCache.nodes_in_group(get_tree(), "fires", 0.25):
		if fire is Node3D and is_instance_valid(fire):
			var fire_pos: Vector3 = fire.global_position
			fire_pos.y = point.y
			if fire_pos.distance_to(point) < 3.0:
				return true
	return false

func _is_shore_point(point: Vector3) -> bool:
	if _world == null or not _world.has_method("_is_shore") or _is_bridge_point(point):
		return false
	return _world._is_shore(point.x, point.z)

func _set_hidden(hidden: bool) -> void:
	_is_hidden = hidden
	visible = not hidden
	collision_layer = 0 if hidden else 1
	collision_mask = 0
	if hidden:
		_move_speed = 0.0
		velocity = Vector3.ZERO

## Gece bitince/tekrar görünür olunca olduğu yerden devam eder; ışınlanmaz.
func _reappear() -> void:
	velocity = Vector3.ZERO
	_move_speed = 0.0
	_hidden_timer = 0.0
	_set_hidden(false)
	_pick_target()
	_retarget_timer = _rng.randf_range(9.0, 18.0)

## Köprü üstü "su" bölgesi yürünebilir sayılır; diğer su/kıyı/ateş/çiftlik engeldir.
func _is_unsafe_point(point: Vector3) -> bool:
	return (_is_water_point(point) and not _is_bridge_point(point)) or _is_shore_point(point) or _is_fire_point(point) or _is_farm_point(point)

## Yasak alan içinde kalındıysa (ör. zemin değişti) ışınlanmadan çıkış yönü.
func _find_exit_point() -> Vector3:
	# Çiftliğin tamamı yaklaşık 8x6 m olduğundan 3 m'lik tek halka içeride
	# kalabiliyor. İçeride sıkışmış Eren için giderek genişleyen halkalar dene.
	for radius in [3.0, 4.5, 6.0, 8.0, 10.0, 12.0]:
		for i in 16:
			var angle := TAU * float(i) / 16.0
			var candidate: Vector3 = global_position + Vector3(cos(angle), 0.0, sin(angle)) * radius
			if _world and _world.has_method("_walk_height"):
				candidate.y = float(_world._walk_height(candidate.x, candidate.z))
			elif _world and _world.has_method("_get_height"):
				candidate.y = float(_world._get_height(candidate.x, candidate.z))
			if not _is_unsafe_point(candidate):
				return candidate
	# Hiçbir halkada güvenli nokta yoksa son güvenli konuma yönel; hedef
	# mevcut (yasak) konum olursa tacir suda hareketsiz kalır.
	return _last_safe_position

## Yakındaki kapalı kapıyı bulur (evin girişi gibi).
func _find_nearby_door() -> Node:
	var space = get_world_3d().direct_space_state
	if space == null:
		return null
	# 4 metre çapında kapı ara
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.0
	query.shape = sphere
	query.transform = Transform3D(Basis(), global_position + Vector3(0, 1.0, 0))
	query.collision_mask = 1
	var results = space.intersect_shape(query, 32)
	for result in results:
		var collider: Node = result.get("collider") as Node
		var node: Node = collider
		while node != null:
			if node.is_in_group("npc_doors") or node.is_in_group("build_door"):
				return node
			node = node.get_parent()
	return null

func _physics_process(delta: float) -> void:
	if _world_night():
		if not _is_hidden:
			_set_hidden(true)
			_hidden_timer = -1.0 # gece boyu aynı yerde gizli
		return

	if _is_hidden:
		if _hidden_timer < 0.0:
			# Gece bitti: aynı konumda görünür ol ve yürümeye devam et.
			# Işınlanma yok — kaybolduğu yerde belirir.
			_reappear()
			return
		_hidden_timer -= delta
		if _hidden_timer <= 0.0:
			_reappear()
		return

	# Hedef sec / hedefe ilerle
	var in_hazard := _is_unsafe_point(global_position)
	var dist := 0.0
	var dir := Vector3.ZERO
	
	# Kapı kontrolü: yakınındaki kapalı kapıyı aç
	var near_door := _find_nearby_door()
	if near_door != null and near_door.has_method("toggle"):
		if ("is_open" in near_door and not bool(near_door.get("is_open"))) \
				or ("_is_open" in near_door and not bool(near_door.get("_is_open"))):
			near_door.toggle()
	
	if in_hazard:
		# Yasak alana girildiyse ışınlanma; en yakın güvenli çıkışa yürü.
		# Çıkış her karede son güvenli noktaya dönmesin diye kilitlenir;
		# ilerleme kesilirse yeniden seçilir.
		if not _has_hazard_exit or _hazard_stuck_timer > 0.9:
			_hazard_exit = _find_exit_point()
			_has_hazard_exit = true
			_hazard_stuck_timer = 0.0
		_target = _hazard_exit
		_retarget_timer = 2.0
		var to_safe := _target - global_position
		to_safe.y = 0.0
		dist = to_safe.length()
		dir = to_safe / maxf(dist, 0.001)
		# Çiftlikten çıkışta da çitleri ray/silindir taramasıyla dolaş; çıkış
		# hedefi güvenli olsa bile aradaki çite düz yürümek sıkışmaya yol açar.
		if _world and _world.has_method("_npc_steer_dir"):
			dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.45, true)
	else:
		_has_hazard_exit = false
		_retarget_timer -= delta
		var to := _target - global_position
		to.y = 0.0
		dist = to.length()
		if dist < 1.6 or _retarget_timer <= 0.0:
			_pick_target()
			_retarget_timer = _rng.randf_range(9.0, 18.0)
			to = _target - global_position
			to.y = 0.0
			dist = to.length()
		dir = to / maxf(dist, 0.001)
		# Duvar/ağaç içinden geçmesin: yönü engellere göre saptır
		if _world and _world.has_method("_npc_steer_dir"):
			dir = _world._npc_steer_dir(global_position, dir, get_rid(), 0.9, 0.45, true)
		# Suya/ateşe/çiftliğe doğru gitmesin; önündeki yolu ve hedefi kontrol et.
		var ahead := global_position + dir * 2.0
		if _is_unsafe_point(ahead) or _is_unsafe_point(_target):
			if _is_unsafe_point(ahead):
				var escape_target := _find_exit_point()
				if escape_target.distance_squared_to(global_position) > 0.01:
					_target = escape_target
				else:
					_pick_target()
			else:
				_pick_target()
			_retarget_timer = _rng.randf_range(9.0, 18.0)
			# Ani duruş yok: mevcut hız yumuşakça sıfıra iner.
			_move_speed = NpcLocomotion.ease_speed(_move_speed, 0.0, 4.5, 6.5, delta)
			velocity = NpcLocomotion.velocity(_heading, _move_speed)
			move_and_slide()
			_update_walk_anim(delta)
			return

	var target_dist_before_move := dist
	var pos_before_move := global_position

	# Uzak hedefe koşarak gider, yakındaysa normal tempoda yürür.
	# Hız ve yön anında değişmez: ivme ile hızlanır, varışa yaklaştıkça
	# yavaşlar, dönüşler sınırlı dönüş hızıyla yay çizer.
	var target_speed := 0.0
	if dist > 0.05:
		var base := 5.2 if dist > 18.0 else speed
		target_speed = base * clampf(dist / 2.5, 0.15, 1.0)
	if dir.length_squared() > 0.001:
		_heading = NpcLocomotion.turn(_heading, atan2(dir.x, dir.z), 2.6, delta)
	_move_speed = NpcLocomotion.ease_speed(_move_speed, target_speed, 4.5, 6.5, delta)
	# Yer hizine oturt (gravity'siz, arazi yuksekligine yapiskan)
	velocity = NpcLocomotion.velocity(_heading, _move_speed)
	move_and_slide()
	var target_dist_after_move := Vector2(_target.x - global_position.x, _target.z - global_position.z).length()
	if in_hazard:
		# Suda çıkışa doğru ilerleme yoksa çıkış noktası yeniden seçilir.
		if global_position.distance_to(pos_before_move) < _move_speed * delta * 0.3:
			_hazard_stuck_timer += delta
		else:
			_hazard_stuck_timer = maxf(_hazard_stuck_timer - delta * 2.0, 0.0)
	elif _move_speed > 0.8 and target_dist_after_move >= target_dist_before_move - 0.02:
		_stuck_timer += delta
	else:
		_stuck_timer = maxf(_stuck_timer - delta * 2.0, 0.0)
	if _stuck_timer > 0.9:
		# Çit köşesi veya su kıyısı boyunca ilerleme sağlanamıyorsa mevcut
		# hedefi zorlamayı bırakıp yeni, güvenli bir hedef seç.
		_pick_target()
		_retarget_timer = _rng.randf_range(2.0, 4.0)
		_stuck_timer = 0.0
	if not _is_unsafe_point(global_position):
		_last_safe_position = global_position
	# Uzun süre takılan tacir kısa bir zıplamayla kurtulmayı dener.
	if _stuck_timer > 0.3 or _hazard_stuck_timer > 0.3:
		_stuck_clock += delta
	else:
		_stuck_clock = maxf(_stuck_clock - delta * 0.5, 0.0)
	var hop_now := _stuck_clock > 2.0
	if hop_now:
		_stuck_clock = 0.0
	var hop_state := NpcLocomotion.hop(_hop_offset, _hop_vy, delta, hop_now)
	_hop_offset = hop_state.x
	_hop_vy = hop_state.y
	if _world and _world.has_method("_walk_height"):
		var gy: float = _world._walk_height(global_position.x, global_position.z)
		global_position.y = lerpf(global_position.y, gy + _hop_offset, clampf(delta * 10.0, 0.0, 1.0))
	elif _world and _world.has_method("_get_height"):
		var gy: float = _world._get_height(global_position.x, global_position.z)
		global_position.y = lerpf(global_position.y, gy + _hop_offset, clampf(delta * 10.0, 0.0, 1.0))

	rotation.y = _heading

	_update_walk_anim(delta)

func _process(delta: float) -> void:
	_tick_npc_alert(delta)

## Yürüme animasyonu: KayKit rig'li karakterin Idle / Walking_A klipleri.
func _update_walk_anim(_delta: float) -> void:
	if _model == null or _is_hidden:
		return
	var walking := Vector2(velocity.x, velocity.z).length_squared() > 0.05
	_current_anim = "Walking_A" if walking else "Idle"
	NpcModels.sync(_model, _current_anim, Vector2(velocity.x, velocity.z).length())

func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.7
	col.shape = cs
	col.position.y = 0.85
	add_child(col)

	# Quaternius modern iş insanı modeli (CC0): gezgin tüccar.
	_model = NpcModels.spawn("Business.glb", 1.8, _visual)
	if _model:
		NpcModels.play(_model, "Idle")
		_current_anim = "Idle"

	var label := Label3D.new()
	label.text = _tr("merchant.title")
	label.position = Vector3(0, 2.3, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.modulate = Color(1.0, 0.9, 0.6)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.7)
	_visual.add_child(label)


func _setup_npc_alert() -> void:
	_alert_label = Label3D.new()
	_alert_label.text = "!"
	_alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_label.font_size = 72
	_alert_label.modulate = Color(1.0, 0.2, 0.15)
	_alert_label.outline_size = 14
	_alert_label.outline_modulate = Color(0, 0, 0, 0.85)
	_alert_label.position = Vector3(0, 2.55, 0)
	_alert_label.visible = false
	add_child(_alert_label)

func is_npc_alerted() -> bool:
	return _alert_timer > 0.0

func _trigger_npc_alert() -> void:
	_alert_timer = NPC_ALERT_TIME
	if _alert_label:
		_alert_label.visible = true

func _tick_npc_alert(delta: float) -> void:
	if _alert_timer <= 0.0:
		return
	_alert_timer -= delta
	if _alert_timer <= 0.0 and _alert_label:
		_alert_label.visible = false

func hit_by_projectile(hit_pos: Vector3 = Vector3.ZERO) -> void:
	_trigger_npc_alert()
	# Ok yiyince tüccar oyuncudan uzaklaşır
	var away := global_position - hit_pos
	away.y = 0.0
	if away.length_squared() > 0.01:
		_target = global_position + away.normalized() * 14.0
		_retarget_timer = 999.0

func hit_by_stone(_vel: Vector3) -> void:
	_trigger_npc_alert()
	_retarget_timer = 0.0

func _npc_alert_notice() -> void:
	var w := get_parent()
	if w and w.has_method("_show_notice"):
		w._show_notice(LanguageManager.t("notice.npc_angry"))

func interact_hint() -> String:
	if is_npc_alerted():
		return ""
	return LanguageManager.t("hint.merchant")

func dialog_line() -> String:
	if _chat_idx == 0:
		return LanguageManager.t("merchant.greet")
	var keys := ["merchant.chat1", "merchant.chat2", "merchant.chat3"]
	return LanguageManager.t(keys[(_chat_idx - 1) % keys.size()])

func next_chat_line() -> String:
	_chat_idx += 1
	return dialog_line()

func _open_trade_ui(player: Node) -> void:
	var tu := get_node_or_null("../TradeUI")
	if tu and tu.has_method("open"):
		tu.open(player)

# "Ada hakkında" seçeneği: hikâye ilerlemesine göre bağlamsal ipucu verir.
func _story_hint_line() -> String:
	var w := get_parent()
	if w == null:
		return LanguageManager.t("merchant.hint_default")
	if w.get("eagle_defeated") == true:
		return LanguageManager.t("merchant.hint_final")
	if w.get("boss_defeated") == true:
		if w.get("eagle_unlocked") == true:
			return LanguageManager.t("merchant.hint_eagle")
		return LanguageManager.t("merchant.hint_mid")
	if w.get("boss_unlocked") == true:
		return LanguageManager.t("merchant.hint_arena")
	if w.get("boss_unlocked") != true and int(w.get("spider_kills")) > 0:
		return LanguageManager.t("merchant.hint_hunt")
	return LanguageManager.t("merchant.hint_start")

func _travel_to_city() -> void:
	var w := get_parent()
	if w and w.has_method("_travel_to_city"):
		w._travel_to_city()

func interact_with_player(player: Node) -> void:
	if player == null or player.get("in_drone") == true:
		return
	var w := get_parent()
	if w == null:
		return
	if is_npc_alerted():
		_npc_alert_notice()
		return
	_dialogue_action = ""
	DialogueManager.passed_cue.connect(_on_merchant_passed_cue)
	DialogueFlow.start_dialogue("res://dialogues/merchant.dialogue", "start", player, [w, self], func() -> void:
		DialogueManager.passed_cue.disconnect(_on_merchant_passed_cue)
		if _dialogue_action == "trade":
			_open_trade_ui(player)
		elif _dialogue_action == "city":
			_travel_to_city()
		_dialogue_action = ""
	)

func _on_merchant_passed_cue(cue: String) -> void:
	if cue == "trade" or cue == "city":
		_dialogue_action = cue
