class_name NpcModels
extends RefCounted
## NPC karakter yükleyici.
## İki kaynak kullanır:
##  - KayKit Adventurers (CC0): medieval/fantezi karakterler (Knight, Mage, Barbarian...)
##  - Quaternius Ultimate Modular Men/Women (CC0): modern günlük karakterler
##    (Casual, Hoodie, Business, Punk, Worker, Beach, WomanCasual, Woman, WomanDress)
## İkisi de rig'li ve çok sayıda animasyon içerir.

const DIR := "res://assets/models/npcs/"
const MODERN_DIR := DIR + "modern/"

## Modelin doğal yüksekliği (birim). İstenen gerçek boyuta (metre) ölçeklemek için kullanılır.
const NATURAL_HEIGHT := {
	"Knight.glb": 3.19,
	"Mage.glb": 3.12,
	"Rogue.glb": 3.07,
	"Rogue_Hooded.glb": 3.13,
	"Barbarian.glb": 3.07,
	"Casual.glb": 1.86,
	"Hoodie.glb": 1.87,
	"Business.glb": 1.86,
	"Punk.glb": 1.96,
	"Worker.glb": 1.87,
	"Beach.glb": 1.88,
	"WomanCasual.glb": 1.85,
	# Eski Quaternius kadın rig'leri GLB'de 100x ölçekli geliyor; gerçek boy ~1.7 m.
	"Woman.glb": 4.65,
	"WomanDress.glb": 4.69,
}

## KayKit tarzı mantıksal animasyon adı -> alternatif adaylar.
## Quaternius rig'lerinde animasyonlar "Rig|Walk" biçiminde gelir.
const ANIM_ALIASES := {
	"Idle": ["Idle", "Idle_Neutral", "Female_Idle", "Female_Standing"],
	"Walking_A": ["Walking_A", "Walk", "Female_Walk"],
	"Walking_B": ["Walking_B", "Walk", "Female_Walk"],
	"Walking_C": ["Walking_C", "Walk", "Female_Walk"],
	"Sit_Chair_Idle": ["Sit_Chair_Idle", "Female_Sitting"],
}

## Karakteri örnekler, boyunu height (metre) olacak şekilde ölçekler ve
## parent altına ekler. Önce KayKit klasörüne, sonra modern/ alt klasörüne bakar.
## Başarısız olursa null döner.
static func spawn(model_file: String, height: float, parent: Node) -> Node3D:
	var path := DIR + model_file
	if not ResourceLoader.exists(path):
		path = MODERN_DIR + model_file
	if not ResourceLoader.exists(path):
		push_warning("NpcModels: model bulunamadı: " + path)
		return null
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.scale = Vector3.ONE * (height / float(NATURAL_HEIGHT.get(model_file, 2.3)))
	_hide_hand_items(inst)
	_matte_materials(inst)
	parent.add_child(inst)
	return inst

## Gövde/kıyafet materyallerini mat yapar (parlak yüzey yok). Gözler
## (emission'lı veya adında "eye" geçen) parlak kalır.
static func _matte_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surface in mi.get_surface_override_material_count():
			var mat := mi.get_surface_override_material(surface)
			if mat == null:
				mat = mi.mesh.surface_get_material(surface) if mi.mesh else null
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if sm.emission_enabled or sm.resource_name.to_lower().contains("eye"):
					continue
				sm.roughness = maxf(sm.roughness, 0.85)
				sm.metallic = 0.0
				sm.metallic_specular = 0.3
	for c in node.get_children():
		_matte_materials(c)

## KayKit GLB'leri tüm silah/aksesuarları (handslot.l/r altındaki mesh'ler)
## içerir; NPC'lerin eli silahsız görünsün diye gizlenir.
## Kask/pelerin gibi bone üstü eşyalar (head/chest attachment) korunur.
static func _hide_hand_items(node: Node) -> void:
	if node is BoneAttachment3D and String(node.name).begins_with("handslot"):
		for c in node.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
	for c in node.get_children():
		_hide_hand_items(c)

## Model ağacı içindeki ilk AnimationPlayer'ı bulur.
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

## İstenen adı rig'in gerçek animasyon adına çevirir.
## Sıra: tam eşleşme -> alias adayları -> "Rig|Ad" kısa ad eşleşmesi.
static func _resolve(ap: AnimationPlayer, anim_name: String) -> String:
	if ap.has_animation(anim_name):
		return anim_name
	var candidates: Array = ANIM_ALIASES.get(anim_name, [anim_name])
	for cand in candidates:
		if ap.has_animation(cand):
			return cand
	for real in ap.get_animation_list():
		var parts := String(real).split("|")
		var short := parts[parts.size() - 1]
		if short == anim_name or candidates.has(short):
			return real
	return ""

## Animasyonu varsa ve zaten çalmıyorsa başlatır.
static func play(model: Node, anim_name: String) -> void:
	var ap := _ap(model)
	if ap == null:
		return
	var resolved := _resolve(ap, anim_name)
	if resolved == "":
		return
	if ap.current_animation != resolved:
		ap.play(resolved)
	ap.speed_scale = 1.0

## AnimationPlayer'ı model üzerinde önbelleğe alır (her kare arama yapmamak için).
static func _ap(model: Node) -> AnimationPlayer:
	if model == null:
		return null
	var cached: Variant = model.get_meta("npc_ap") if model.has_meta("npc_ap") else null
	if cached is AnimationPlayer and is_instance_valid(cached):
		return cached
	var ap := anim_player(model)
	if ap:
		model.set_meta("npc_ap", ap)
	return ap

## Yürüme animasyonlarının referans hızları (m/s). Karakterin gerçek hızı
## bunlara bölünerek playback_speed ayarlanır; ayak kayması önlenir.
const REF_WALK_SPEED := {
	"Walking_A": 1.4,
	"Walking_B": 1.4,
	"Walking_C": 1.55,
	"Walk": 1.25,
	"Female_Walk": 1.25,
}

## Her kare çağrılır: animasyonu gerekirse değiştirir ve speed_scale'i
## gerçek hareket hızına göre ayarlar (idle'da 1.0'a döner).
static func sync(model: Node, anim_name: String, speed: float) -> void:
	var ap := _ap(model)
	if ap == null:
		return
	var resolved := _resolve(ap, anim_name)
	if resolved == "":
		return
	if ap.current_animation != resolved:
		ap.play(resolved)
	var short := resolved.get_slice("|", resolved.get_slice_count("|") - 1)
	var refr := float(REF_WALK_SPEED.get(short, REF_WALK_SPEED.get(anim_name, 0.0)))
	if refr > 0.0:
		# speed_scale'i kare kare yumuşat: ani hız değişimleri (durma,
		# koşuya geçme) animasyonda sıçrama yapmasın.
		var now := Time.get_ticks_msec()
		var last := float(model.get_meta("npc_sync_ms", now))
		var dt := clampf(float(now - last) / 1000.0, 0.0, 0.1)
		model.set_meta("npc_sync_ms", now)
		var cur := float(model.get_meta("npc_anim_speed", speed))
		var sm := lerpf(cur, speed, clampf(dt * 10.0, 0.0, 1.0))
		model.set_meta("npc_anim_speed", sm)
		ap.speed_scale = clampf(sm / refr, 0.5, 2.0)
	else:
		ap.speed_scale = 1.0
