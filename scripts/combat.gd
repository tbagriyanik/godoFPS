class_name Combat
extends RefCounted

## Savaş çekirdeği: hasar türleri, düşman zayıflık/direnç tablosu ve tür bazlı
## hasar dağıtımı. Silahlar, düşmanlar, zırh ve savaş geri bildirimi aynı
## sözlüğü paylaşır; böylece "ateşli ok zırhlı örümceği yakar, taş ise
## kabuğunu kırar" gibi kurallar tek yerde tanımlı kalır.
##
## Düşmanlar iki yoldan biriyle hasar alır:
##   1) Yeni API: take_typed_damage(amount, type, hit_pos, source) -> float
##   2) Eski API: hit_by_projectile / hit_by_stone / hit_by_pickaxe / hit_by_melee
## İkinci yol için zayıflık çarpanı eski "proj_damage_mult" meta'sıyla taşınır,
## böylece mevcut hayvan/boss kodları değişmeden zayıflık sisteminden faydalanır.

enum DamageType {
	BLUNT,     # künt: taş, balta ağır darbesi, muhafız yumruğu
	PIERCE,    # delici: ok, arbalet bolt'u, kazma
	SLASH,     # kesici: kılıç, pençe
	FIRE,      # ateş: ateşli ok, mangal, patlama alevi
	POISON,    # zehir: zehirli ok, örümcek ısırığı
	EXPLOSIVE, # patlayıcı: patlayıcı ok
	SHADOW,    # karanlık: gece yaratığı
}

const TYPE_KEYS: Array[String] = ["blunt", "pierce", "slash", "fire", "poison", "explosive", "shadow"]

## Tür -> geri bildirim rengi (uçan yazı ve HUD etiketleri için).
const TYPE_COLORS: Array[Color] = [
	Color(0.82, 0.84, 0.88), # blunt
	Color(0.70, 0.85, 1.00), # pierce
	Color(1.00, 0.72, 0.55), # slash
	Color(1.00, 0.55, 0.15), # fire
	Color(0.55, 0.95, 0.35), # poison
	Color(1.00, 0.40, 0.20), # explosive
	Color(0.62, 0.45, 0.95), # shadow
]

const WEAK_THRESHOLD := 1.25
const RESIST_THRESHOLD := 0.75

## Varsayılan: her tür normal hasar. Yalnızca istisnalar yazılır.
const NEUTRAL_PROFILE: Dictionary = {}

## Düşman arketipleri. 0.0 = bağışık, <1 dirençli, >1 zayıf.
const PROFILES: Dictionary = {
	# Örümcekler kitin zırhlı: ateş ve künt darbeden nefret eder, zehre bağışık.
	"spider": {
		DamageType.FIRE: 2.0, DamageType.BLUNT: 1.25, DamageType.POISON: 0.0,
		DamageType.EXPLOSIVE: 1.5,
	},
	"fast_spider": {
		DamageType.FIRE: 2.2, DamageType.BLUNT: 1.4, DamageType.POISON: 0.0,
		DamageType.EXPLOSIVE: 1.6,
	},
	"brute_spider": {
		DamageType.FIRE: 1.6, DamageType.BLUNT: 1.1, DamageType.POISON: 0.0,
		DamageType.EXPLOSIVE: 1.4, DamageType.SLASH: 0.85,
	},
	# Zırhlı örümcek: kesici/delici kabuğa işlemez; künt darbe ve patlama kırar.
	"armored_spider": {
		DamageType.SLASH: 0.35, DamageType.PIERCE: 0.5, DamageType.BLUNT: 2.0,
		DamageType.FIRE: 1.6, DamageType.EXPLOSIVE: 2.2, DamageType.POISON: 0.0,
	},
	# Maden muhafızı: canlı taş. Delici silahlar işe yaramaz, patlama/künt kırar.
	"mine_guardian": {
		DamageType.PIERCE: 0.25, DamageType.SLASH: 0.55, DamageType.BLUNT: 0.9,
		DamageType.FIRE: 1.35, DamageType.EXPLOSIVE: 2.0, DamageType.POISON: 0.0,
		DamageType.SHADOW: 0.5,
	},
	# Gece yaratığı: gölgeden doğar; ateş onu dağıtır, ok neredeyse işlemez.
	"night_creature": {
		DamageType.FIRE: 2.4, DamageType.SHADOW: 0.0, DamageType.PIERCE: 0.5,
		DamageType.SLASH: 1.0, DamageType.BLUNT: 0.85, DamageType.POISON: 0.3,
		DamageType.EXPLOSIVE: 1.5,
	},
	# Boss'lar: ateş zayıflığı ikinci fazda çevre etkileşimini ödüllendirir.
	"bear": {DamageType.FIRE: 1.6, DamageType.PIERCE: 1.15, DamageType.POISON: 0.6, DamageType.EXPLOSIVE: 1.3},
	"eagle": {DamageType.PIERCE: 1.3, DamageType.FIRE: 1.25, DamageType.POISON: 0.7},
	# Kanlı hayvan: kesici deliciye normal, patlama/ateş yıkıcı.
	"animal": {DamageType.FIRE: 1.5, DamageType.EXPLOSIVE: 1.4},
}

## Hasar türünün yerelleştirilmiş adı ("Ateş", "Kesici" ...).
static func type_name(kind: int) -> String:
	var idx: int = clampi(kind, 0, TYPE_KEYS.size() - 1)
	return LanguageManager.t("dmg." + TYPE_KEYS[idx])

static func type_color(kind: int) -> Color:
	return TYPE_COLORS[clampi(kind, 0, TYPE_COLORS.size() - 1)]

## Hedefin arketip anahtarı: düşman "combat_archetype" taşır ya da
## combat_profile()/archetype() metoduyla kendini bildirir.
static func archetype_of(target: Object) -> String:
	if target == null or not is_instance_valid(target):
		return ""
	if target.has_method("combat_archetype_key"):
		var k = target.call("combat_archetype_key")
		if k != null and str(k) != "":
			return str(k)
	if "combat_archetype" in target:
		var v = target.get("combat_archetype")
		if v != null and str(v) != "":
			return str(v)
	return ""

static func profile_for(target: Object) -> Dictionary:
	if target != null and is_instance_valid(target) and target.has_method("combat_profile"):
		var p = target.call("combat_profile")
		if p is Dictionary:
			return p
	return PROFILES.get(archetype_of(target), NEUTRAL_PROFILE)

## Hedefin bu hasar türüne karşı çarpanı (1.0 = nötr, 0.0 = bağışık).
static func multiplier_for(target: Object, kind: int) -> float:
	var profile := profile_for(target)
	return float(profile.get(kind, 1.0))

static func is_weak(target: Object, kind: int) -> bool:
	return multiplier_for(target, kind) >= WEAK_THRESHOLD

static func is_resistant(target: Object, kind: int) -> bool:
	return multiplier_for(target, kind) <= RESIST_THRESHOLD

## Hasarı hedefe iletir. Döndürülen değer uygulanan (çarpanlı) hasardır.
## source: geri bildirimi gösterecek oyuncu (opsiyonel).
## legacy_power: yalnızca eski API'li düşmanlar için hasar ölçeği (ok çekişi,
## vuruş gücü). Yeni API'li düşmanlarda hasar amount ile gelir.
static func deliver(target: Object, amount: float, kind: int, hit_pos: Vector3 = Vector3.ZERO,
		source: Object = null, feedback: bool = true, legacy_power: float = 1.0) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var mult := multiplier_for(target, kind)
	if feedback:
		weakness_feedback(target, mult, kind, hit_pos, source)
	if mult <= 0.0:
		return 0.0
	var applied := amount * mult
	if target.has_method("take_typed_damage"):
		target.call("take_typed_damage", applied, kind, hit_pos, source)
		return applied
	# Eski düşman API'si: çarpanı meta ile taşı ve uygun vuruş metodunu seç.
	if target.has_method("hit_by_melee"):
		target.call("hit_by_melee", applied, kind, hit_pos, source)
		return applied
	if target.has_method("hit_by_stone") and kind == DamageType.BLUNT:
		_legacy_call(target, "hit_by_stone", mult * legacy_power, hit_pos)
		return applied
	if target.has_method("hit_by_projectile"):
		_legacy_call(target, "hit_by_projectile", mult * legacy_power, hit_pos)
		return applied
	if target.has_method("hit_by_pickaxe"):
		target.call("hit_by_pickaxe")
		return applied
	return 0.0

## Eski metodun okuduğu hasar ölçeğini (çoğu düşmanda "kaç birim vuruş")
## zayıflık çarpanıyla ölçekleyip çağırır.
static func _legacy_call(target: Object, method: String, scale: float, hit_pos: Vector3) -> void:
	target.set_meta("proj_damage_mult", maxf(scale, 0.05))
	# hit_by_stone gibi konum almayan eski imzalar isabet noktasını meta'dan okur.
	target.set_meta("last_hit_pos", hit_pos)
	if method == "hit_by_stone":
		target.call(method, Vector3(0.0, 0.0, -12.0))
	else:
		target.call(method, hit_pos)
	if is_instance_valid(target):
		if target.has_meta("proj_damage_mult"):
			target.remove_meta("proj_damage_mult")
		if target.has_meta("last_hit_pos"):
			target.remove_meta("last_hit_pos")

## Zayıflık/direnç/bağışıklık geri bildirimi: uçan yazı + ses + kıvılcım.
static func weakness_feedback(target: Object, mult: float, kind: int, hit_pos: Vector3,
		source: Object = null) -> void:
	if mult == 1.0:
		return
	var pos := hit_pos
	if not pos.is_finite() or pos == Vector3.ZERO:
		if target is Node3D:
			pos = (target as Node3D).global_position + Vector3(0.0, 1.2, 0.0)
		else:
			return
	var text := ""
	var color := Color.WHITE
	var big := false
	if mult <= 0.0:
		text = LanguageManager.t("combat.immune") % type_name(kind)
		color = Color(0.72, 0.74, 0.80)
	elif mult >= WEAK_THRESHOLD:
		text = LanguageManager.t("combat.weak") % [type_name(kind), mult]
		color = Color(1.0, 0.86, 0.30)
		big = true
	elif mult <= RESIST_THRESHOLD:
		text = LanguageManager.t("combat.resist") % [type_name(kind), mult]
		color = Color(0.62, 0.78, 1.0)
	else:
		return
	_popup(source, target, text, pos, color, 28 if big else 22)
	if big:
		SFX.play_2d(SFX.make_weakness_ding())
		if target is Node3D:
			SFX.spawn_sparkle_particles(pos, color, 14)
	elif mult <= 0.0:
		SFX.play_2d(SFX.make_resist_thud())

static func _popup(source: Object, target: Object, text: String, pos: Vector3, color: Color,
		font_size: int) -> void:
	if source != null and is_instance_valid(source) and source.has_method("_show_floating_text"):
		source.call("_show_floating_text", text, pos, color, font_size, 46.0)
		return
	if not (target is Node3D):
		return
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 28
	lbl.modulate = color
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.1, 0.0)
	(target as Node3D).add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.tween_property(lbl, "position:y", 3.4, 0.7)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.7)
	tw.tween_callback(lbl.queue_free)

## Hedefe süreli hasar (yanma/zehirlenme) bağlar. Aynı türden ikinci etki
## süreyi tazeler, yığılmaz.
static func attach_dot(target: Node3D, kind: int, dps: float, duration: float,
		source: Object = null) -> void:
	if target == null or not is_instance_valid(target) or dps <= 0.0 or duration <= 0.0:
		return
	for child in target.get_children():
		if child is Dot and (child as Dot).kind == kind:
			(child as Dot).refresh(dps, duration)
			return
	var dot := Dot.new()
	dot.setup(target, kind, dps, duration, source)
	target.add_child(dot)

static func has_dot(target: Node3D, kind: int) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	for child in target.get_children():
		if child is Dot and (child as Dot).kind == kind:
			return true
	return false

## Süreli hasar düğümü: yarım saniyelik vuruşlara böler, görselini hedefe
## yapıştırır (ateşte alev, zehirde yeşil kabarcık).
class Dot extends Node:
	var kind: int = Combat.DamageType.FIRE
	var dps: float = 2.0
	var remaining: float = 3.0
	var source: Object = null
	var _target: Node3D = null
	var _accum: float = 0.0
	var _tick_step: float = 0.5
	var _visual: Node3D = null

	func setup(target: Node3D, type: int, damage_per_sec: float, duration: float, src: Object) -> void:
		_target = target
		kind = type
		dps = damage_per_sec
		remaining = duration
		source = src
		name = "CombatDot"
		_build_visual()

	func refresh(damage_per_sec: float, duration: float) -> void:
		dps = maxf(dps, damage_per_sec)
		remaining = maxf(remaining, duration)

	func _build_visual() -> void:
		_visual = Node3D.new()
		_visual.position = Vector3(0.0, 0.6, 0.0)
		add_child(_visual)
		var parts := CPUParticles3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.07
		mesh.height = 0.14
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Combat.type_color(kind)
		mat.emission_enabled = true
		mat.emission = Combat.type_color(kind)
		mat.emission_energy_multiplier = 2.0
		mesh.material = mat
		parts.mesh = mesh
		parts.amount = 14
		parts.lifetime = 0.7
		parts.direction = Vector3(0.0, 1.0, 0.0)
		parts.spread = 40.0
		parts.initial_velocity_min = 0.3
		parts.initial_velocity_max = 1.0
		parts.gravity = Vector3(0.0, 0.6, 0.0) if kind == Combat.DamageType.FIRE else Vector3(0.0, 0.25, 0.0)
		parts.scale_amount_min = 0.5
		parts.scale_amount_max = 1.1
		_visual.add_child(parts)
		if kind == Combat.DamageType.FIRE:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.25)
			light.light_energy = 1.2
			light.omni_range = 4.0
			light.shadow_enabled = false
			_visual.add_child(light)

	func _process(delta: float) -> void:
		if _target == null or not is_instance_valid(_target) or _target.is_queued_for_deletion():
			queue_free()
			return
		remaining -= delta
		if remaining <= 0.0:
			queue_free()
			return
		_accum += dps * delta
		if _accum >= _tick_step:
			var amount := _accum
			_accum = 0.0
			Combat.deliver(_target, amount, kind, Vector3.ZERO, source, false)
		if _visual and is_instance_valid(_visual):
			var pulse := 1.0 + sin(float(Time.get_ticks_msec()) * 0.02) * 0.12
			_visual.scale = Vector3.ONE * pulse
