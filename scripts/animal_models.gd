class_name AnimalModels
extends RefCounted
## İndirilen ücretsiz düşük poli hayvan GLB'leri için yükleyici.
## Kaynaklar: poly.pizza üzerinden Quaternius (CC0) ve birkaç CC-BY model
## (atıf: assets/models/CREDITS.md). Çoğu rig'li + animasyonlu; animasyonsuz
## olanlar animal.gd içinde prosedürel "garnish" ile canlandırılır.

const DIR := "res://assets/models/animals/"

## animal_type -> model ayarları.
## h: hedef yükseklik (metre, AABB'ye göre ölçeklenir).
## anims: idle/walk/run/rest/attack/eat -> GLB animasyon adı (son parça ile eşleşir).
## garnish: animasyonsuz modeller için prosedürel hareket türü.
const MODELS := {
	"rabbit":    {"file": "RabbitF.glb",    "h": 0.42, "garnish": "hop"},
	"bird":      {"file": "Bird.glb",       "h": 0.34, "body_scale": Vector3(0.92, 0.98, 0.92), "anims": {"idle": "Idle", "walk": "Idle", "run": "Idle", "rest": "Idle"}},
	"crab":      {"file": "Crab1.glb",      "h": 0.36, "body_scale": Vector3(1.08, 1.0, 1.08), "anims": {"idle": "Idle", "walk": "Walk", "run": "Walk", "attack": "Bite_Front", "rest": "Idle"}},
	"squirrel":  {"file": "SquirrelLP2.glb", "h": 0.30, "garnish": "scurry"},
	"snake":     {"file": "Snake.glb",      "h": 0.55, "anims": {"idle": "Snake_Idle", "walk": "Snake_Walk", "run": "Snake_Walk", "attack": "Snake_Attack", "rest": "Snake_Idle"}},
	"duck":      {"file": "Duck1.glb",      "h": 0.54, "garnish": "bob", "body_scale": Vector3(1.08, 1.0, 1.08)},
	"cat":       {"file": "Cat1.glb",       "h": 0.48, "anims": {"idle": "Idle", "walk": "Walk", "run": "Run", "eat": "Idle_Eating", "rest": "Idle"}},
	"dog":       {"file": "Husky.glb",      "h": 0.80, "anims": {"idle": "Idle", "walk": "Walk", "run": "Gallop", "attack": "Attack", "eat": "Eating", "rest": "Idle_2"}},
	"seagull":   {"file": "Seagull1.glb",   "h": 0.45, "garnish": "soar", "yaw": -1.57079632679},
	"hedgehog":  {"file": "Hedgehog.glb",   "h": 0.26, "anims": {"idle": "Idle", "attack": "Attack", "rest": "Idle"}},
	"sheep":     {"file": "Sheep2.glb",     "h": 0.85, "anims": {"idle": "Idle", "walk": "Walk", "run": "Run", "eat": "Idle_Eating", "rest": "Idle"}},
	"wolf":      {"file": "Wolf.glb",       "h": 0.75, "anims": {"idle": "Idle", "walk": "Walk", "run": "Gallop", "attack": "Attack", "eat": "Eating", "rest": "Idle_2"}},
	"wild_dog":  {"file": "Husky.glb",      "h": 0.60, "anims": {"idle": "Idle", "walk": "Walk", "run": "Gallop", "attack": "Attack", "eat": "Eating", "rest": "Idle_2"}},
}

static var _scene_cache: Dictionary = {}

static func has_model(animal_type: String) -> bool:
	return MODELS.has(animal_type)

static func garnish_of(animal_type: String) -> String:
	return str(MODELS.get(animal_type, {}).get("garnish", ""))

## Modelin AABB yüksekliğine göre hedef boya ölçeklenmiş örnek döndürür.
static func spawn(animal_type: String, parent: Node) -> Node3D:
	var cfg: Dictionary = MODELS.get(animal_type, {})
	if cfg.is_empty():
		return null
	var file := str(cfg["file"])
	var inst := _instantiate(file)
	if inst == null:
		return null
	var target_h := float(cfg.get("h", 0.5))
	var aabb := _aabb_of(inst)
	if aabb.size.y > 0.001:
		inst.scale = Vector3.ONE * (target_h / aabb.size.y)
	else:
		var s := target_h / maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		inst.scale = Vector3.ONE * s
	var body_scale: Variant = cfg.get("body_scale", Vector3.ONE)
	if body_scale is Vector3:
		inst.scale *= body_scale
	# Modelin alt yüzeyi ayağın durduğu yere (origin) otursun; bazı GLB'lerin
	# kök kemiği merkezi gövde hizasındadır, bu yüzden yükseklik farkı giderilir.
	inst.position.y = -aabb.position.y * inst.scale.y
	parent.add_child(inst)
	return inst

static func _instantiate(file: String) -> Node3D:
	var path := DIR + file
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var ps = _scene_cache[path]
	if ps == null:
		return null
	return (ps as PackedScene).instantiate() as Node3D

static func anim_player(model: Node) -> AnimationPlayer:
	if model == null:
		return null
	if model is AnimationPlayer:
		return model
	for c in model.get_children():
		var r := anim_player(c)
		if r != null:
			return r
	return null

## İstenen mantıksal animasyonu GLB'deki gerçek ada çözüp (varsa) çalar.
## Ad eşleşmesi: tam ad > son '|' parçası > sonda eşleşme.
static func play(model: Node, logical: String, animal_type: String = "") -> void:
	var ap := anim_player(model)
	if ap == null:
		return
	var want := _resolve_anim(ap, animal_type, logical)
	if want == "" or ap.current_animation == want:
		return
	ap.play(want)
	ap.speed_scale = 1.0

## Mantıksal animasyon → referans hız (m/s). Gerçek hızla orantılanarak
## playback hızı ayarlanır; ayak kayması (foot sliding) önlenir.
const REF_SPEED := {"walk": 1.3, "run": 4.0}

## Her kare çağrılabilir: animasyonu gerekirse değiştirir ve speed_scale'i
## gerçek hareket hızına göre ayarlar.
static func sync(model: Node, logical: String, animal_type: String, speed: float) -> void:
	if model == null:
		return
	var ap: AnimationPlayer = model.get_meta("animal_ap") if model.has_meta("animal_ap") else null
	if ap == null or not is_instance_valid(ap):
		ap = anim_player(model)
		if ap == null:
			return
		model.set_meta("animal_ap", ap)
	var want := _resolve_anim(ap, animal_type, logical)
	if want == "":
		return
	if ap.current_animation != want:
		ap.play(want)
	var refr := float(REF_SPEED.get(logical, 0.0))
	if refr > 0.0:
		ap.speed_scale = clampf(speed / refr, 0.5, 2.2)
	else:
		ap.speed_scale = 1.0

static func _resolve_anim(ap: AnimationPlayer, animal_type: String, logical: String) -> String:
	var cfg: Dictionary = MODELS.get(animal_type, {})
	var anims: Dictionary = cfg.get("anims", {})
	var target := str(anims.get(logical, anims.get("idle", "")))
	if target == "":
		return ""
	if ap.has_animation(target):
		return target
	# "Armature|Walk" gibi önekli adlarda son parçayı dene
	for a in ap.get_animation_list():
		var an := String(a)
		if an.get_slice("|", an.get_slice_count("|") - 1) == target:
			return an
		if an.ends_with("|" + target):
			return an
	return ""

## Düğüm AABB yüksekliğine göre uniform ölçekler (prosedürel modeller için).
static func fit_height(node: Node3D, target_h: float) -> void:
	var aabb := _aabb_of(node)
	if aabb.size.y > 0.001:
		node.scale = Vector3.ONE * (target_h / aabb.size.y)

static func _aabb_of(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a := m.mesh.get_aabb()
		var xf := _global_xform(m, node)
		var corners := [
			a.position,
			a.position + Vector3(a.size.x, 0, 0),
			a.position + Vector3(0, a.size.y, 0),
			a.position + Vector3(0, 0, a.size.z),
			a.position + Vector3(a.size.x, a.size.y, 0),
			a.position + Vector3(a.size.x, 0, a.size.z),
			a.position + Vector3(0, a.size.y, a.size.z),
			a.end,
		]
		for c in corners:
			var p: Vector3 = xf * c
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out

static func _global_xform(node: Node3D, stop_at: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != stop_at and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
