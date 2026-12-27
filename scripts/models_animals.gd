@tool
extends RefCounted

## Hayvan modelleri: tavsän, kuþ, yengeç, sincap, yılan (kertengele), kedi, köpek, martý, kirpi, koyun.
## Yardımcı metodlar için models.gd üzerindeki Models sabitine baðlýdýr.

const Models := preload("res://scripts/models.gd")
const MD := preload("res://scripts/model_detail.gd")

# --- Tavşan -----------------------------------------------------------------

static func build_rabbit(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Rabbit"

	var tint := rng.randf_range(-0.07, 0.07)
	var fur := Models._material(Color(clampf(0.74 + tint, 0.0, 1.0), clampf(0.68 + tint, 0.0, 1.0), clampf(0.60 + tint * 0.8, 0.0, 1.0)), 0.98)
	var fur_light := Models._material(Color(clampf(0.91 + tint, 0.0, 1.0), clampf(0.88 + tint, 0.0, 1.0), clampf(0.83 + tint, 0.0, 1.0)), 0.98)
	var fur_dark := Models._material(Color(clampf(0.46 + tint, 0.0, 1.0), clampf(0.40 + tint, 0.0, 1.0), clampf(0.34 + tint, 0.0, 1.0)), 0.98)
	var ear_inner := Models._material(Color(0.84, 0.55, 0.55), 0.95)
	var nose_mat := Models._material(Color(0.78, 0.47, 0.47), 0.8)

	var body := Models._pivot("Body", Vector3(0.0, -0.03, 0.0))
	root.add_child(body)

	# Gövde: uzun gövde, arka kalça, açık renkli göğüs
	body.add_child(Models._sphere("Torso", 0.14, Vector3(0.0, 0.23, 0.0), fur, Vector3(1.0, 0.92, 1.30)))
	body.add_child(Models._sphere("Haunch", 0.135, Vector3(0.0, 0.25, -0.15), fur, Vector3(1.05, 1.0, 0.92)))
	body.add_child(Models._sphere("Chest", 0.115, Vector3(0.0, 0.24, 0.13), fur_light, Vector3(0.95, 0.95, 0.85)))

	# Baş: kafa, burun, gözler, yanak, bıyık
	var head := Models._pivot("Head", Vector3(0.0, 0.36, 0.15))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.095, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(Models._sphere("CheekL", 0.048, Vector3(0.045, -0.025, 0.04), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._sphere("CheekR", 0.048, Vector3(-0.045, -0.025, 0.04), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._sphere("Muzzle", 0.062, Vector3(0.0, -0.03, 0.075), fur_light, Vector3(0.85, 0.75, 1.0)))
	head.add_child(Models._sphere("Nose", 0.015, Vector3(0.0, -0.018, 0.128), nose_mat))
	Models._wet_highlight(head, "NoseShine", Vector3(0.0, -0.012, 0.135), 0.006)
	head.add_child(Models._sphere("Mouth", 0.018, Vector3(0.0, -0.05, 0.105), Models._material(Color(0.55, 0.35, 0.35), 0.9), Vector3(1.2, 0.45, 0.8)))
	Models._eye(head, "EyeL", Vector3(0.048, 0.018, 0.065), 0.019)
	Models._eye(head, "EyeR", Vector3(-0.048, 0.018, 0.065), 0.019)
	# Sırt tüyleri
	Models._fur_tufts(body, "Back", 5, Vector3(0.0, 0.34, 0.10), Vector3(0.0, 0.34, -0.16), fur_light, 0.045, 0.010)
	# Bıyıklar
	var whisker_mat := Models._material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 3:
			var wy := -0.03 - float(i) * 0.012
			var wz := 0.11 + float(i) * 0.004
			var whisker := Models._box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.09, 0.003, 0.003), Vector3(0.07 * side, wy, wz), whisker_mat)
			whisker.rotation.z = 0.12 * side * (float(i) - 1.0)
			whisker.rotation.y = -0.25 * side
			head.add_child(whisker)

	# Kulaklar: birbirinden ayrık, dışa doğru açık
	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.058 * side, 0.075, -0.012))
		ear.rotation = Vector3(-0.12, 0.0, 0.30 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.026, 0.20, Vector3(0.0, 0.10, 0.0), fur))
		ear.add_child(Models._capsule("EarInner", 0.014, 0.145, Vector3(0.0, 0.095, 0.015), ear_inner, Vector3(1.0, 1.0, 0.4)))

	# Bacaklar: önler ince, arkalar güçlü + pati detayları
	for side in [1.0, -1.0]:
		var front := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.08 * side, 0.14, 0.10))
		body.add_child(front)
		front.add_child(Models._capsule("Shin", 0.024, 0.12, Vector3(0.0, -0.025, 0.0), fur))
		front.add_child(Models._sphere("Foot", 0.030, Vector3(0.0, -0.075, 0.018), fur_dark, Vector3(0.8, 0.6, 1.25)))
		front.add_child(Models._sphere("Toe1", 0.012, Vector3(0.012 * side, -0.09, 0.04), fur_light, Vector3(0.7, 0.5, 1.1)))
		front.add_child(Models._sphere("Toe2", 0.012, Vector3(-0.012 * side, -0.09, 0.04), fur_light, Vector3(0.7, 0.5, 1.1)))

	for side in [1.0, -1.0]:
		var back := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.08 * side, 0.16, -0.12))
		body.add_child(back)
		back.add_child(Models._capsule("Thigh", 0.045, 0.16, Vector3(0.0, -0.015, -0.01), fur, Vector3(1.0, 1.0, 1.30)))
		back.add_child(Models._sphere("Foot", 0.040, Vector3(0.0, -0.075, -0.03), fur_dark, Vector3(0.9, 0.6, 1.35)))
		back.add_child(Models._sphere("Toe1", 0.014, Vector3(0.014 * side, -0.092, -0.06), fur_light, Vector3(0.7, 0.5, 1.2)))
		back.add_child(Models._sphere("Toe2", 0.014, Vector3(-0.014 * side, -0.092, -0.06), fur_light, Vector3(0.7, 0.5, 1.2)))

	body.add_child(Models._sphere("Tail", 0.05, Vector3(0.0, 0.29, -0.25), fur_light))
	body.add_child(Models._sphere("TailFluff", 0.035, Vector3(0.0, 0.31, -0.27), Models._material(Color(0.98, 0.96, 0.93), 1.0)))

	# Tavşan FPS oyuncusu (1.8 m) ile orantılı görünürlük için büyütüldü.
	root.scale = Vector3.ONE * rng.randf_range(1.30, 1.55)
	return root

# --- Kuş --------------------------------------------------------------------

static func build_bird(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Bird"

	var tint := rng.randf_range(-0.06, 0.06)
	var plumage := Models._material(Color(clampf(0.18 + tint, 0.0, 1.0), clampf(0.62 + tint, 0.0, 1.0), clampf(0.28 + tint, 0.0, 1.0)), 0.82)
	var plumage_light := Models._material(Color(clampf(0.58 + tint, 0.0, 1.0), clampf(0.86 + tint, 0.0, 1.0), clampf(0.42 + tint, 0.0, 1.0)), 0.85)
	var plumage_dark := Models._material(Color(clampf(0.08 + tint, 0.0, 1.0), clampf(0.36 + tint, 0.0, 1.0), clampf(0.16 + tint, 0.0, 1.0)), 0.88)
	var beak_mat := Models._material(Color(0.95, 0.72, 0.20), 0.45)
	var leg_mat := Models._material(Color(0.75, 0.55, 0.30), 0.70)

	var body := Models._pivot("Body", Vector3.ZERO)
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.105, Vector3.ZERO, plumage, Vector3(0.78, 0.88, 1.35)))
	body.add_child(Models._sphere("Breast", 0.078, Vector3(0.0, -0.012, 0.075), plumage_light, Vector3(0.82, 0.80, 0.90)))
	body.add_child(Models._sphere("Back", 0.088, Vector3(0.0, 0.035, -0.05), plumage_dark, Vector3(0.80, 0.56, 1.12)))

	# Baş: kafa, gaga, gözler
	var head := Models._pivot("Head", Vector3(0.0, 0.085, 0.125))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.064, Vector3.ZERO, plumage))
	var crest := Models._cone("Crest", 0.018, 0.055, Vector3(0.0, 0.068, -0.018), plumage_dark)
	crest.rotation.x = -0.45
	head.add_child(crest)
	var beak := Models._cone("Beak", 0.026, 0.09, Vector3(0.0, -0.005, 0.082), beak_mat)
	beak.rotation.x = PI / 2.0 - 0.2
	head.add_child(beak)
	Models._eye(head, "EyeL", Vector3(0.040, 0.012, 0.042), 0.013)
	Models._eye(head, "EyeR", Vector3(-0.040, 0.012, 0.042), 0.013)

	# Kanatlar: gövdeden dışarı taşan, katmanlı tüyler
	for side in [1.0, -1.0]:
		var wing := Models._pivot("WingL" if side > 0.0 else "WingR", Vector3(0.055 * side, 0.02, -0.01))
		body.add_child(wing)
		wing.add_child(Models._box("Coverts", Vector3(0.095, 0.035, 0.19), Vector3(0.045 * side, 0.0, -0.03), plumage))
		var p1 := Models._box("Prim1", Vector3(0.20, 0.017, 0.050), Vector3(0.115 * side, -0.004, -0.010), plumage_dark)
		p1.rotation.y = 0.30 * side
		wing.add_child(p1)
		var p2 := Models._box("Prim2", Vector3(0.18, 0.015, 0.045), Vector3(0.105 * side, -0.011, -0.065), plumage_dark)
		p2.rotation.y = 0.18 * side
		wing.add_child(p2)
		var p3 := Models._box("Prim3", Vector3(0.15, 0.013, 0.040), Vector3(0.095 * side, -0.017, -0.115), plumage_dark)
		p3.rotation.y = 0.08 * side
		wing.add_child(p3)

	# Kuyruk
	var tail := Models._pivot("Tail", Vector3(0.0, 0.01, -0.15))
	tail.rotation.x = 0.3
	body.add_child(tail)
	for i in [-1.0, 0.0, 1.0]:
		var feather := Models._box("TailFeather%d" % int(i + 2.0), Vector3(0.030, 0.008, 0.16), Vector3(0.03 * i, 0.0, -0.065), plumage_dark)
		feather.rotation.y = 0.20 * i
		tail.add_child(feather)

	# Bacaklar ve ayaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegL" if side > 0.0 else "LegR", Vector3(0.03 * side, -0.08, 0.0))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.008, 0.08, Vector3(0.0, -0.04, 0.0), leg_mat))
		for toe in [-1.0, 0.0, 1.0]:
			var toe_mesh := Models._box("Toe%d" % int(toe + 2.0), Vector3(0.012, 0.005, 0.04), Vector3(0.012 * toe, -0.082, 0.02), leg_mat)
			toe_mesh.rotation.y = 0.45 * toe
			leg.add_child(toe_mesh)

	root.scale = Vector3.ONE * rng.randf_range(0.92, 1.08)
	return root

# --- Yengeç -----------------------------------------------------------------

static func build_crab(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Crab"

	var shell_mat := Models._material(Color(clampf(0.86 + rng.randf_range(-0.08, 0.06), 0.0, 1.0), clampf(0.28 + rng.randf_range(-0.06, 0.08), 0.0, 1.0), clampf(0.18 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.55)
	var claw_mat := Models._material(Color(0.95, 0.42, 0.24), 0.48)
	var leg_mat := Models._material(Color(0.76, 0.24, 0.15), 0.65)

	var body := Models._pivot("Body", Vector3(0.0, 0.05, 0.0))
	root.add_child(body)

	body.add_child(Models._sphere("Shell", 0.16, Vector3.ZERO, shell_mat, Vector3(1.3, 0.7, 1.1)))
	body.add_child(Models._sphere("ShellTop", 0.12, Vector3(0.0, 0.04, 0.0), shell_mat, Vector3(1.1, 0.5, 0.9)))

	var head := Models._pivot("Head", Vector3(0.0, 0.0, 0.14))
	body.add_child(head)
	for side in [1.0, -1.0]:
		var eye_stalk := Models._pivot("EyeStalkL" if side > 0.0 else "EyeStalkR", Vector3(0.04 * side, 0.02, 0.10))
		head.add_child(eye_stalk)
		Models._eye(eye_stalk, "Eye", Vector3(0.0, 0.03, 0.0), 0.018)

	for side in [1.0, -1.0]:
		var claw := Models._pivot("ClawL" if side > 0.0 else "ClawR", Vector3(0.13 * side, 0.02, 0.08))
		body.add_child(claw)
		claw.rotation.z = 0.4 * side
		claw.add_child(Models._sphere("PincerBase", 0.048, Vector3(0.085 * side, 0.0, 0.07), claw_mat, Vector3(0.85, 0.72, 1.25)))
		var upper := Models._cone("ClawUpper", 0.024, 0.10, Vector3(0.09 * side, 0.020, 0.135), claw_mat)
		upper.rotation.x = PI * 0.5 - 0.18
		claw.add_child(upper)
		var lower := Models._cone("ClawLower", 0.020, 0.085, Vector3(0.09 * side, -0.018, 0.128), Models._material(Color(0.58, 0.16, 0.10), 0.60))
		lower.rotation.x = PI * 0.5 + 0.18
		claw.add_child(lower)

	for leg_i in 4:
		for side in [1.0, -1.0]:
			var leg := Models._pivot("Leg%d_L" % leg_i if side > 0.0 else "Leg%d_R" % leg_i, Vector3(0.10 * side, 0.0, 0.02 - leg_i * 0.04))
			body.add_child(leg)
			var angle: float = 0.3 * float(side) + float(leg_i) * 0.15
			leg.rotation.z = angle
			leg.add_child(Models._capsule("LegSeg1", 0.012, 0.10, Vector3(0.06 * side, -0.02, -0.02), leg_mat))
			leg.add_child(Models._capsule("LegSeg2", 0.010, 0.08, Vector3(0.05 * side, -0.06, -0.04), leg_mat))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
	return root

# --- Sincap -----------------------------------------------------------------

static func build_squirrel(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Squirrel"

	var fur := Models._material(Color(clampf(0.70 + rng.randf_range(-0.08, 0.08), 0.0, 1.0), clampf(0.50 + rng.randf_range(-0.08, 0.08), 0.0, 1.0), clampf(0.35 + rng.randf_range(-0.08, 0.08), 0.0, 1.0)), 0.95)
	var fur_light := Models._material(Color(clampf(0.90 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.70 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.95)
	var nose_mat := Models._material(Color(0.70, 0.45, 0.40), 0.8)

	var body := Models._pivot("Body", Vector3(0.0, 0.08, 0.0))
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.09, Vector3(0.0, 0.08, 0.0), fur, Vector3(0.9, 0.85, 1.1)))
	body.add_child(Models._sphere("Chest", 0.075, Vector3(0.0, 0.06, 0.09), fur_light, Vector3(0.85, 0.85, 0.8)))
	body.add_child(Models._sphere("BellyStripe", 0.06, Vector3(0.0, 0.04, 0.02), fur_light, Vector3(0.75, 0.7, 1.05)))

	var head := Models._pivot("Head", Vector3(0.0, 0.14, 0.10))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.065, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(Models._sphere("CheekL", 0.03, Vector3(0.03, -0.022, 0.035), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._sphere("CheekR", 0.03, Vector3(-0.03, -0.022, 0.035), fur_light, Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._sphere("Muzzle", 0.04, Vector3(0.0, -0.02, 0.06), fur_light, Vector3(0.8, 0.75, 1.0)))
	head.add_child(Models._sphere("Nose", 0.01, Vector3(0.0, -0.012, 0.085), nose_mat))
	Models._eye(head, "EyeL", Vector3(0.035, 0.01, 0.045), 0.014)
	Models._eye(head, "EyeR", Vector3(-0.035, 0.01, 0.045), 0.014)
	var whisker_mat := Models._material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 2:
			var whisker := Models._box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.065, 0.0025, 0.0025), Vector3(0.05 * side, -0.02 - float(i) * 0.01, 0.075), whisker_mat)
			whisker.rotation.y = -0.28 * side
			whisker.rotation.z = 0.1 * side * (float(i) - 0.5)
			head.add_child(whisker)

	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.045 * side, 0.05, -0.01))
		ear.rotation = Vector3(-0.2, 0.0, 0.35 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.018, 0.12, Vector3(0.0, 0.06, 0.0), fur))
		ear.add_child(Models._capsule("EarInner", 0.01, 0.085, Vector3(0.0, 0.055, 0.01), Models._material(Color(0.92, 0.72, 0.62), 0.9), Vector3(1.0, 1.0, 0.35)))
		ear.add_child(Models._sphere("EarTuft", 0.012, Vector3(0.0, 0.125, 0.0), fur, Vector3(0.8, 1.2, 0.8)))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.06 * side, 0.06, 0.06))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.016, 0.08, Vector3(0.0, -0.02, 0.0), fur))
		leg.add_child(Models._sphere("Foot", 0.022, Vector3(0.0, -0.06, 0.015), fur))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.06 * side, 0.06, -0.04))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.022, 0.10, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(Models._sphere("Foot", 0.025, Vector3(0.0, -0.06, -0.02), fur))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
	return root

# --- Kertengele (eski: Yılan) ----------------------------------------------

static func build_snake(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Lizard"

	var hue := rng.randf_range(-0.08, 0.08)
	var skin_mat := Models._material(Color(clampf(0.30 + hue, 0.0, 1.0), clampf(0.55 + hue, 0.0, 1.0), clampf(0.20 + hue, 0.0, 1.0)), 0.85)
	var skin_dark := Models._material(Color(clampf(0.18 + hue * 0.5, 0.0, 1.0), clampf(0.35 + hue * 0.5, 0.0, 1.0), clampf(0.12 + hue * 0.5, 0.0, 1.0)), 0.88)
	var skin_light := Models._material(Color(clampf(0.55 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.72 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.40 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.82)
	var belly_mat := Models._material(Color(clampf(0.72 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.82 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.52 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.92)
	var crest_mat := Models._material(Color(clampf(0.45 + hue * 0.3, 0.0, 1.0), clampf(0.25 + hue * 0.3, 0.0, 1.0), clampf(0.15 + hue * 0.3, 0.0, 1.0)), 0.9)
	var claw_mat := Models._material(Color(0.82, 0.78, 0.65), 0.75)

	var body := Models._pivot("Body", Vector3(0.0, 0.06, 0.0))
	root.add_child(body)

	# Govde: uzun, silindirik, hafif S kivrimi (kertengele durusu)
	var torso := Models._pivot("Torso", Vector3(0.0, 0.0, 0.0))
	body.add_child(torso)
	var torso_mesh := Models._capsule("TorsoMesh", 0.055, 0.40, Vector3(0.0, 0.0, 0.0), skin_mat)
	torso_mesh.rotation.x = PI / 2.0
	torso.add_child(torso_mesh)
	torso.add_child(Models._sphere("Belly", 0.048, Vector3(0.0, -0.055, 0.0), belly_mat, Vector3(0.9, 0.65, 1.0)))
	# Sirt deseni (yeldek/leopar flakalari)
	for i in 6:
		var zoff := -0.15 + float(i) * 0.06
		body.add_child(Models._sphere("Spot%d" % i, 0.026, Vector3(0.0, 0.06, zoff), skin_dark, Vector3(1.0, 0.45, 1.0)))

	# Kafa: ucgensel kertengele basi, ustte kiriş/kiriş
	var head := Models._pivot("Head", Vector3(0.0, 0.02, 0.28))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.05, Vector3.ZERO, skin_mat, Vector3(1.1, 0.75, 1.35)))
	head.add_child(Models._cone("Snout", 0.02, 0.055, Vector3(0.0, 0.0, 0.085), skin_dark))
	head.add_child(Models._sphere("Jaw", 0.03, Vector3(0.0, -0.02, 0.065), skin_mat, Vector3(0.85, 0.55, 0.95)))
	# Ust agiz kenari
	head.add_child(Models._sphere("LipUpper", 0.018, Vector3(0.0, 0.01, 0.075), skin_light, Vector3(0.9, 0.5, 1.0)))
	# Gozler (yanlara cikmis, buyuk)
	Models._eye(head, "EyeL", Vector3(0.036, 0.012, 0.042), 0.015)
	Models._eye(head, "EyeR", Vector3(-0.036, 0.012, 0.042), 0.015)
	head.add_child(Models._sphere("EyeBulgeL", 0.016, Vector3(0.036, 0.025, 0.038), skin_dark, Vector3(1.0, 0.7, 1.0)))
	head.add_child(Models._sphere("EyeBulgeR", 0.016, Vector3(-0.036, 0.025, 0.038), skin_dark, Vector3(1.0, 0.7, 1.0)))
	# Sirt kirpigi (dusuk, kucuk sivri plakalar)
	for i in 4:
		var zoff := 0.03 + float(i) * 0.045
		var crest := Models._cone("Crest%d" % i, 0.008, 0.03, Vector3(0.0, 0.035, zoff), crest_mat)
		crest.rotation.x = -0.4
		head.add_child(crest)
	# Burun delikleri
	head.add_child(Models._sphere("NostrilL", 0.005, Vector3(0.01, 0.005, 0.105), skin_dark))
	head.add_child(Models._sphere("NostrilR", 0.005, Vector3(-0.01, 0.005, 0.105), skin_dark))

	# Boyun (kisa, esnek)
	var neck := Models._pivot("Neck", Vector3(0.0, 0.0, 0.16))
	body.add_child(neck)
	neck.add_child(Models._capsule("NeckMesh", 0.03, 0.1, Vector3(0.0, 0.0, 0.05), skin_mat))

	# Bacaklar (4 adet, her biri upper + lower + foot + parmaklar)
	for side in [1.0, -1.0]:
		# On bacak
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.1 * side, -0.01, 0.14))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.02, 0.07, Vector3(0.03 * side, -0.005, 0.0), skin_mat))
		leg.add_child(Models._capsule("Shin", 0.016, 0.06, Vector3(0.06 * side, -0.01, 0.005), skin_dark))
		leg.add_child(Models._sphere("Foot", 0.02, Vector3(0.08 * side, -0.02, 0.015), skin_dark, Vector3(1.1, 0.45, 1.25)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.006, Vector3(0.075 * side + 0.014 * toe, -0.025, 0.035), claw_mat))
			leg.add_child(Models._sphere("Claw%d" % int(toe + 2.0), 0.004, Vector3(0.078 * side + 0.016 * toe, -0.03, 0.05), claw_mat))

		# Arka bacak (daha uzun, guclu)
		var leg2 := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.1 * side, -0.01, -0.12))
		body.add_child(leg2)
		leg2.add_child(Models._capsule("Thigh", 0.022, 0.08, Vector3(0.035 * side, -0.005, 0.0), skin_mat))
		leg2.add_child(Models._capsule("Shin", 0.018, 0.07, Vector3(0.07 * side, -0.01, -0.005), skin_dark))
		leg2.add_child(Models._sphere("Foot", 0.022, Vector3(0.09 * side, -0.025, -0.015), skin_dark, Vector3(1.15, 0.48, 1.3)))
		for toe in [-1.0, 0.0, 1.0]:
			leg2.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.007, Vector3(0.085 * side + 0.016 * toe, -0.03, -0.035), claw_mat))
			leg2.add_child(Models._sphere("Claw%d" % int(toe + 2.0), 0.005, Vector3(0.088 * side + 0.018 * toe, -0.035, -0.05), claw_mat))

	# Sirt kirpigi (boyun basindan kuyruk basina kadar)
	for i in 8:
		var zoff := 0.14 - float(i) * 0.035
		var crest := Models._cone("BodyCrest%d" % i, 0.006, 0.025, Vector3(0.0, 0.05, zoff), crest_mat)
		crest.rotation.x = -0.3
		body.add_child(crest)

	# Kuyruk: uzun, inceleyerek biten, hafif egri
	var tail := Models._pivot("Tail", Vector3(0.0, -0.01, -0.26))
	body.add_child(tail)
	tail.rotation.x = 0.1
	tail.add_child(Models._cone("TailBase", 0.022, 0.08, Vector3(0.0, 0.0, -0.035), skin_mat))
	tail.add_child(Models._cone("TailMid", 0.014, 0.07, Vector3(0.0, 0.0, -0.095), skin_dark))
	tail.add_child(Models._cone("TailTip", 0.006, 0.04, Vector3(0.0, 0.0, -0.15), skin_dark))

	root.scale = Vector3.ONE * rng.randf_range(0.9, 1.15)
	return root

# --- Kedi -------------------------------------------------------------------

static func build_cat(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Cat"

	var fur := Models._material(Color(clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.1, 0.1), 0.0, 1.0)), 0.9)
	var fur_light := Models._material(Color(clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.80 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.9)
	var nose_mat := Models._material(Color(0.78, 0.47, 0.47), 0.8)

	var body := Models._pivot("Body", Vector3(0.0, 0.12, 0.0))
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.105, Vector3(0.0, 0.06, 0.0), fur, Vector3(0.84, 0.80, 1.65)))
	body.add_child(Models._sphere("Chest", 0.09, Vector3(0.0, 0.06, 0.08), fur_light, Vector3(0.85, 0.85, 0.8)))

	var head := Models._pivot("Head", Vector3(0.0, 0.16, 0.10))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.07, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.05)))
	head.add_child(Models._sphere("Muzzle", 0.045, Vector3(0.0, -0.02, 0.065), fur_light, Vector3(0.8, 0.75, 1.0)))
	head.add_child(Models._sphere("Nose", 0.012, Vector3(0.0, -0.012, 0.09), nose_mat))
	Models._eye(head, "EyeL", Vector3(0.038, 0.012, 0.05), 0.015)
	Models._eye(head, "EyeR", Vector3(-0.038, 0.012, 0.05), 0.015)

	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.05 * side, 0.05, -0.01))
		ear.rotation = Vector3(-0.12, 0.0, -0.22 * side)
		head.add_child(ear)
		ear.add_child(Models._cone("EarMesh", 0.030, 0.085, Vector3(0.0, 0.032, 0.0), fur))
		ear.add_child(Models._cone("EarInner", 0.018, 0.060, Vector3(0.0, 0.026, 0.014), Models._material(Color(0.86, 0.56, 0.58), 0.85)))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.07 * side, 0.06, 0.06))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.018, 0.10, Vector3(0.0, -0.02, 0.0), fur))
		leg.add_child(Models._sphere("Foot", 0.024, Vector3(0.0, -0.06, 0.015), fur))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.07 * side, 0.06, -0.04))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.024, 0.12, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(Models._sphere("Foot", 0.026, Vector3(0.0, -0.06, -0.02), fur))

	var tail := Models._pivot("Tail", Vector3(0.0, 0.10, -0.08))
	tail.rotation.x = -0.6
	body.add_child(tail)
	tail.add_child(Models._capsule("TailBase", 0.03, 0.20, Vector3(0.0, 0.0, -0.04), fur))
	tail.add_child(Models._capsule("TailMid", 0.025, 0.18, Vector3(0.0, 0.02, -0.16), fur))
	tail.add_child(Models._capsule("TailTip", 0.02, 0.14, Vector3(0.0, 0.03, -0.24), fur_light))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Köpek ------------------------------------------------------------------

static func build_dog(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Dog"

	# Coban kopegi: krem govde, koyu eyer/sirt, koyu yuz maskesi
	var fur := Models._material(Color(clampf(0.90 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.86 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.74 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.92)
	var fur_light := Models._material(Color(0.97, 0.94, 0.88), 0.92)
	var fur_dark := Models._material(Color(0.18, 0.14, 0.12), 0.9)
	var saddle := Models._material(Color(0.32, 0.24, 0.18), 0.9)
	var nose_mat := Models._material(Color(0.12, 0.10, 0.09), 0.75)
	var paw_mat := Models._material(Color(0.28, 0.20, 0.15), 0.85)
	var collar_mat := Models._material(Color(0.75, 0.18, 0.16), 0.7)
	var tag_mat := Models._material(Color(0.95, 0.82, 0.35), 0.35)

	var body := Models._pivot("Body", Vector3(0.0, 0.19, 0.0))
	root.add_child(body)

	# Govde
	body.add_child(Models._sphere("Torso", 0.155, Vector3(0.0, 0.11, -0.01), fur, Vector3(1.05, 0.78, 1.55)))
	body.add_child(Models._sphere("Chest", 0.125, Vector3(0.0, 0.095, 0.16), fur_light, Vector3(0.95, 0.82, 1.0)))
	body.add_child(Models._sphere("Belly", 0.11, Vector3(0.0, 0.06, 0.0), fur_light, Vector3(0.9, 0.65, 1.25)))
	body.add_child(Models._sphere("Rump", 0.13, Vector3(0.0, 0.115, -0.2), fur, Vector3(0.95, 0.82, 1.0)))
	# Sirt eyer deseni
	body.add_child(Models._sphere("Saddle", 0.115, Vector3(0.0, 0.155, -0.08), saddle, Vector3(0.95, 0.45, 1.35)))
	body.add_child(Models._sphere("Shoulder", 0.105, Vector3(0.0, 0.145, 0.08), saddle, Vector3(1.0, 0.45, 0.9)))

	# Boyun + tasma
	body.add_child(Models._capsule("Neck", 0.055, 0.12, Vector3(0.0, 0.17, 0.17), fur))
	body.add_child(Models._sphere("Collar", 0.062, Vector3(0.0, 0.16, 0.17), collar_mat, Vector3(1.0, 0.28, 1.05)))
	body.add_child(Models._sphere("Tag", 0.012, Vector3(0.0, 0.135, 0.225), tag_mat))

	var head := Models._pivot("Head", Vector3(0.0, 0.26, 0.24))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.105, Vector3.ZERO, fur, Vector3(1.0, 0.95, 1.02)))
	# Koyu yuz maskesi
	head.add_child(Models._sphere("Mask", 0.075, Vector3(0.0, 0.01, 0.045), saddle, Vector3(1.0, 0.8, 0.9)))
	head.add_child(Models._sphere("Muzzle", 0.062, Vector3(0.0, -0.03, 0.1), fur_light, Vector3(0.85, 0.72, 1.15)))
	head.add_child(Models._sphere("Jaw", 0.048, Vector3(0.0, -0.055, 0.085), fur_light, Vector3(0.78, 0.45, 1.0)))
	head.add_child(Models._sphere("Nose", 0.022, Vector3(0.0, -0.02, 0.155), nose_mat, Vector3(1.0, 0.8, 0.9)))
	# Kas noktalari
	head.add_child(Models._sphere("BrowL", 0.022, Vector3(0.04, 0.05, 0.06), fur_light))
	head.add_child(Models._sphere("BrowR", 0.022, Vector3(-0.04, 0.05, 0.06), fur_light))
	Models._eye(head, "EyeL", Vector3(0.042, 0.018, 0.082), 0.016)
	Models._eye(head, "EyeR", Vector3(-0.042, 0.018, 0.082), 0.016)
	# Dil
	head.add_child(Models._sphere("Tongue", 0.018, Vector3(0.0, -0.062, 0.125), Models._material(Color(0.85, 0.35, 0.4), 0.6), Vector3(0.7, 0.35, 1.3)))

	# Ucgen dik kulaklar
	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.065 * side, 0.075, -0.01))
		ear.rotation = Vector3(-0.15, 0.0, 0.28 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.028, 0.14, Vector3(0.0, 0.065, 0.0), saddle))
		ear.add_child(Models._capsule("EarInner", 0.016, 0.1, Vector3(0.0, 0.06, 0.012), fur_light))
		ear.add_child(Models._sphere("EarTip", 0.014, Vector3(0.0, 0.13, 0.0), fur_dark))

	# On bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.095 * side, 0.07, 0.12))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.036, 0.13, Vector3(0.0, -0.01, 0.0), fur))
		leg.add_child(Models._capsule("Shin", 0.028, 0.13, Vector3(0.0, -0.085, 0.005), fur_light))
		var paw := Models._pivot("Paw", Vector3(0.0, -0.145, 0.015))
		leg.add_child(paw)
		paw.add_child(Models._sphere("PawPad", 0.038, Vector3.ZERO, paw_mat, Vector3(1.0, 0.55, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			paw.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.013, Vector3(0.02 * toe, -0.005, 0.032), paw_mat))

	# Arka bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.105 * side, 0.08, -0.14))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.042, 0.14, Vector3(0.0, -0.02, -0.015), fur))
		leg.add_child(Models._capsule("Shin", 0.03, 0.12, Vector3(0.0, -0.09, 0.0), fur_light))
		var paw := Models._pivot("Paw", Vector3(0.0, -0.145, -0.005))
		leg.add_child(paw)
		paw.add_child(Models._sphere("PawPad", 0.04, Vector3.ZERO, paw_mat, Vector3(1.0, 0.55, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			paw.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.014, Vector3(0.02 * toe, -0.005, -0.032), paw_mat))

	# Gur kuyruk (yukari kivrik)
	var tail := Models._pivot("Tail", Vector3(0.0, 0.18, -0.23))
	tail.rotation.x = -0.7
	body.add_child(tail)
	tail.add_child(Models._capsule("TailBase", 0.042, 0.16, Vector3(0.0, 0.02, -0.03), saddle))
	var tip := Models._pivot("TailTip", Vector3(0.0, 0.05, -0.12))
	tip.rotation.x = 0.75
	tail.add_child(tip)
	tip.add_child(Models._capsule("TailCurl", 0.036, 0.14, Vector3(0.0, 0.0, -0.05), fur_dark))
	tip.add_child(Models._sphere("TailTuft", 0.042, Vector3(0.0, 0.005, -0.11), fur_dark, Vector3(1.0, 1.0, 1.25)))

	root.scale = Vector3.ONE * rng.randf_range(1.15, 1.35)
	return root


# --- Martı ------------------------------------------------------------------

static func build_seagull(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Seagull"

	var plumage := Models._material(Color(clampf(0.90 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.92 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.95 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.92)
	var wing_tip := Models._material(Color(0.25, 0.3, 0.35), 0.92)
	var beak_mat := Models._material(Color(0.98, 0.75, 0.2), 0.55)
	var leg_mat := Models._material(Color(0.85, 0.55, 0.30), 0.70)

	var body := Models._pivot("Body", Vector3.ZERO)
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.10, Vector3.ZERO, plumage, Vector3(0.85, 0.9, 1.2)))
	body.add_child(Models._sphere("Breast", 0.075, Vector3(0.0, -0.01, 0.07), plumage, Vector3(0.88, 0.85, 0.85)))

	var head := Models._pivot("Head", Vector3(0.0, 0.075, 0.11))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.06, Vector3.ZERO, plumage))
	var beak := Models._cone("Beak", 0.022, 0.075, Vector3(0.0, -0.004, 0.07), beak_mat)
	beak.rotation.x = PI / 2.0 - 0.2
	head.add_child(beak)
	Models._eye(head, "EyeL", Vector3(0.035, 0.01, 0.04), 0.011)
	Models._eye(head, "EyeR", Vector3(-0.035, 0.01, 0.04), 0.011)

	for side in [1.0, -1.0]:
		var wing := Models._pivot("WingL" if side > 0.0 else "WingR", Vector3(0.05 * side, 0.015, -0.01))
		body.add_child(wing)
		wing.add_child(Models._box("Coverts", Vector3(0.085, 0.03, 0.18), Vector3(0.04 * side, 0.0, -0.03), plumage))
		var p1 := Models._box("Prim1", Vector3(0.18, 0.015, 0.045), Vector3(0.105 * side, -0.004, -0.01), wing_tip)
		p1.rotation.y = 0.30 * side
		wing.add_child(p1)
		var p2 := Models._box("Prim2", Vector3(0.16, 0.013, 0.04), Vector3(0.095 * side, -0.01, -0.06), wing_tip)
		p2.rotation.y = 0.18 * side
		wing.add_child(p2)

	var tail := Models._pivot("Tail", Vector3(0.0, 0.01, -0.12))
	tail.rotation.x = 0.25
	body.add_child(tail)
	for i in [-1.0, 0.0, 1.0]:
		var feather := Models._box("TailFeather%d" % int(i + 2.0), Vector3(0.025, 0.007, 0.14), Vector3(0.025 * i, 0.0, -0.06), plumage)
		feather.rotation.y = 0.15 * i
		tail.add_child(feather)

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegL" if side > 0.0 else "LegR", Vector3(0.025 * side, -0.07, 0.0))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.007, 0.07, Vector3(0.0, -0.035, 0.0), leg_mat))
		for toe in [-1.0, 0.0, 1.0]:
			var toe_mesh := Models._box("Toe%d" % int(toe + 2.0), Vector3(0.01, 0.004, 0.035), Vector3(0.01 * toe, -0.072, 0.018), leg_mat)
			toe_mesh.rotation.y = 0.4 * toe
			leg.add_child(toe_mesh)

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Kirpi ------------------------------------------------------------------

static func build_hedgehog(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Hedgehog"

	var fur := Models._material(Color(clampf(0.52 + rng.randf_range(-0.06, 0.06), 0.0, 1.0), clampf(0.40 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.30 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.95)
	var fur_light := Models._material(Color(clampf(0.86 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.78 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.68 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.95)
	var spine_dark := Models._material(Color(0.22, 0.18, 0.16), 0.9)
	var spine_light := Models._material(Color(0.72, 0.64, 0.54), 0.9)
	var nose_mat := Models._material(Color(0.18, 0.12, 0.10), 0.7)

	var body := Models._pivot("Body", Vector3(0.0, 0.06, 0.0))
	root.add_child(body)

	# Gövde ve dikenli sırt
	body.add_child(Models._sphere("Belly", 0.11, Vector3(0.0, 0.06, 0.0), fur_light, Vector3(1.05, 0.75, 1.2)))
	body.add_child(Models._sphere("Back", 0.12, Vector3(0.0, 0.10, -0.02), spine_dark, Vector3(1.05, 0.85, 1.2)))

	# Dikenler (küçük koniler)
	for row in 3:
		var z := -0.08 + float(row) * 0.07
		var count := 5 - row
		for i in count:
			var t := 0.0 if count <= 1 else float(i) / float(count - 1)
			var x := lerpf(-0.10, 0.10, t)
			var y := 0.14 - absf(x) * 0.25 + float(row) * 0.01
			var spine := Models._cone("Spine_%d_%d" % [row, i], 0.012, 0.055, Vector3(x, y, z), spine_dark if (i + row) % 2 == 0 else spine_light)
			spine.rotation.x = -0.35 - float(row) * 0.15
			spine.rotation.z = x * 1.2
			body.add_child(spine)

	var head := Models._pivot("Head", Vector3(0.0, 0.09, 0.14))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.06, Vector3.ZERO, fur_light, Vector3(1.0, 0.9, 1.1)))
	head.add_child(Models._sphere("CheekL", 0.028, Vector3(0.03, -0.02, 0.035), Models._material(Color(0.92, 0.86, 0.78), 0.95), Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._sphere("CheekR", 0.028, Vector3(-0.03, -0.02, 0.035), Models._material(Color(0.92, 0.86, 0.78), 0.95), Vector3(0.9, 0.75, 0.9)))
	head.add_child(Models._cone("Snout", 0.032, 0.09, Vector3(0.0, -0.015, 0.07), fur))
	var snout_tip := head.get_node("Snout") as MeshInstance3D
	if snout_tip:
		snout_tip.rotation.x = PI / 2.0
	head.add_child(Models._sphere("Nose", 0.012, Vector3(0.0, -0.012, 0.11), nose_mat))
	Models._eye(head, "EyeL", Vector3(0.032, 0.012, 0.05), 0.012)
	Models._eye(head, "EyeR", Vector3(-0.032, 0.012, 0.05), 0.012)
	var whisker_mat := Models._material(Color(0.95, 0.93, 0.9), 0.6)
	for side in [1.0, -1.0]:
		for i in 2:
			var whisker := Models._box("Whisker%d_%s" % [i, "L" if side > 0.0 else "R"], Vector3(0.05, 0.002, 0.002), Vector3(0.045 * side, -0.02 - float(i) * 0.008, 0.085), whisker_mat)
			whisker.rotation.y = -0.25 * side
			head.add_child(whisker)

	for side in [1.0, -1.0]:
		var ear := Models._sphere("EarL" if side > 0.0 else "EarR", 0.018, Vector3(0.04 * side, 0.035, -0.01), fur, Vector3(0.7, 1.0, 0.5))
		head.add_child(ear)

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.07 * side, 0.03, 0.06))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.016, 0.07, Vector3(0.0, -0.015, 0.0), fur))
		leg.add_child(Models._sphere("Foot", 0.02, Vector3(0.0, -0.05, 0.012), fur))
		leg.add_child(Models._sphere("Paw", 0.012, Vector3(0.0, -0.058, 0.028), Models._material(Color(0.75, 0.62, 0.55), 0.9), Vector3(1.1, 0.5, 1.1)))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.07 * side, 0.03, -0.05))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.018, 0.08, Vector3(0.0, -0.015, -0.005), fur))
		leg.add_child(Models._sphere("Foot", 0.022, Vector3(0.0, -0.05, -0.01), fur))
		leg.add_child(Models._sphere("Paw", 0.013, Vector3(0.0, -0.058, -0.025), Models._material(Color(0.75, 0.62, 0.55), 0.9), Vector3(1.1, 0.5, 1.1)))

	body.add_child(Models._sphere("Tail", 0.018, Vector3(0.0, 0.05, -0.16), fur, Vector3(0.8, 0.7, 1.0)))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Koyun ------------------------------------------------------------------
static func build_sheep(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Sheep"

	var wool := Models._material(Color(0.93, 0.92, 0.88), 1.0)
	var wool_shade := Models._material(Color(0.82, 0.81, 0.78), 1.0)
	var skin := Models._material(Color(0.28, 0.26, 0.24), 0.9)

	var body := Models._pivot("Body", Vector3(0.0, 0.18, 0.0))
	root.add_child(body)

	# Yünlü gövde
	body.add_child(Models._sphere("WoolBody", 0.20, Vector3(0.0, 0.12, 0.0), wool, Vector3(1.15, 0.95, 1.45)))
	body.add_child(Models._sphere("WoolTop", 0.16, Vector3(0.0, 0.22, -0.02), wool, Vector3(1.1, 0.8, 1.25)))
	body.add_child(Models._sphere("WoolRear", 0.15, Vector3(0.0, 0.12, -0.18), wool_shade, Vector3(1.0, 0.9, 0.9)))
	body.add_child(Models._sphere("WoolFront", 0.14, Vector3(0.0, 0.10, 0.18), wool_shade, Vector3(1.0, 0.85, 0.9)))

	var head := Models._pivot("Head", Vector3(0.0, 0.22, 0.28))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.085, Vector3.ZERO, skin, Vector3(0.9, 0.95, 1.15)))
	head.add_child(Models._sphere("Snout", 0.055, Vector3(0.0, -0.025, 0.07), skin, Vector3(0.85, 0.7, 1.1)))
	head.add_child(Models._sphere("Nose", 0.02, Vector3(0.0, -0.035, 0.12), Models._material(Color(0.18, 0.16, 0.15), 0.7)))
	Models._eye(head, "EyeL", Vector3(0.055, 0.015, 0.045), 0.012)
	Models._eye(head, "EyeR", Vector3(-0.055, 0.015, 0.045), 0.012)
	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.075 * side, 0.01, -0.01))
		ear.rotation = Vector3(0.2, 0.0, 0.9 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.018, 0.09, Vector3(0.03 * side, -0.01, 0.0), skin))

	for side in [1.0, -1.0]:
		for front in [1.0, -1.0]:
			var name := "LegF" if front > 0.0 else "LegB"
			name += "L" if side > 0.0 else "R"
			var leg := Models._pivot(name, Vector3(0.11 * side, 0.02, 0.14 * front))
			body.add_child(leg)
			leg.add_child(Models._capsule("Shin", 0.028, 0.18, Vector3(0.0, -0.09, 0.0), skin))
			leg.add_child(Models._sphere("Hoof", 0.03, Vector3(0.0, -0.18, 0.01), Models._material(Color(0.16, 0.14, 0.13), 0.8), Vector3(1.0, 0.6, 1.1)))

	var tail := Models._pivot("Tail", Vector3(0.0, 0.18, -0.28))
	body.add_child(tail)
	tail.add_child(Models._sphere("TailMesh", 0.04, Vector3(0.0, -0.01, -0.02), wool))

	root.scale = Vector3.ONE * rng.randf_range(0.95, 1.1)
	return root

# --- Kaplumbağa ------------------------------------------------------------

static func build_turtle(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Turtle"

	var shell := Models._material(Color(clampf(0.34 + rng.randf_range(-0.06, 0.06), 0.0, 1.0), clampf(0.45 + rng.randf_range(-0.06, 0.06), 0.0, 1.0), clampf(0.24 + rng.randf_range(-0.06, 0.06), 0.0, 1.0)), 0.8)
	var shell_dark := Models._material(Color(clampf(0.20 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.28 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.15 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.85)
	var skin := Models._material(Color(clampf(0.42 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.55 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.32 + rng.randf_range(-0.05, 0.05), 0.0, 1.0)), 0.92)
	var belly := Models._material(Color(clampf(0.78 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.72 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.52 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.92)
	var eye_mat := Models._material(Color(0.10, 0.09, 0.08), 0.5)

	var body := Models._pivot("Body", Vector3(0.0, 0.05, 0.0))
	root.add_child(body)

	# Kabuk: kubbe gövde + alt karapax
	body.add_child(Models._sphere("Carapace", 0.17, Vector3(0.0, 0.02, 0.0), shell, Vector3(1.05, 0.62, 1.25)))
	body.add_child(Models._sphere("Plastron", 0.14, Vector3(0.0, -0.02, 0.0), belly, Vector3(1.0, 0.45, 1.2)))

	# Kabuk scute'ları: orta sırada 6 plaka (ScuteMid0..5), üst/alt sıralar
	for i in 6:
		var zoff := -0.10 + float(i) * 0.04
		body.add_child(Models._sphere("ScuteMid%d" % i, 0.052, Vector3(0.0, 0.145, zoff), shell_dark, Vector3(1.05, 0.32, 1.05)))
	for i in 5:
		var zoff := -0.085 + float(i) * 0.045
		body.add_child(Models._sphere("ScuteTop%d" % i, 0.048, Vector3(0.0, 0.135, zoff), shell_dark, Vector3(1.0, 0.30, 1.0)))
	for side in [1.0, -1.0]:
		for i in 4:
			var zoff := -0.07 + float(i) * 0.05
			body.add_child(Models._sphere("ScuteSide%d_%s" % [i, "L" if side > 0.0 else "R"], 0.045, Vector3(0.105 * side, 0.10, zoff), shell, Vector3(0.5, 0.28, 1.0)))

	# Kafa
	var head := Models._pivot("Head", Vector3(0.0, 0.03, 0.24))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.055, Vector3.ZERO, skin, Vector3(0.95, 0.85, 1.05)))
	head.add_child(Models._sphere("Snout", 0.038, Vector3(0.0, -0.008, 0.055), skin, Vector3(0.9, 0.7, 1.1)))
	head.add_child(Models._sphere("Nose", 0.012, Vector3(0.0, -0.002, 0.095), eye_mat))
	Models._eye(head, "EyeL", Vector3(0.030, 0.015, 0.040), 0.013)
	Models._eye(head, "EyeR", Vector3(-0.030, 0.015, 0.040), 0.013)
	head.add_child(Models._sphere("BeakUpper", 0.014, Vector3(0.0, 0.006, 0.085), Models._material(Color(0.85, 0.72, 0.45), 0.75), Vector3(0.8, 0.5, 1.2)))

	# Yüz pulları
	for side in [1.0, -1.0]:
		head.add_child(Models._sphere("Cheek%s" % ("L" if side > 0.0 else "R"), 0.025, Vector3(0.035 * side, -0.015, 0.02), skin))

	# Dört ayak: önler daha kısa, arkalar daha geniş
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.12 * side, -0.02, 0.14))
		body.add_child(leg)
		leg.add_child(Models._capsule("Shin", 0.030, 0.07, Vector3(0.0, -0.035, 0.0), skin))
		leg.add_child(Models._sphere("Foot", 0.038, Vector3(0.0, -0.075, 0.02), skin, Vector3(1.0, 0.55, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.011, Vector3(0.015 * toe, -0.088, 0.045), skin))

	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.12 * side, -0.02, -0.14))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.035, 0.08, Vector3(0.0, -0.035, 0.0), skin))
		leg.add_child(Models._sphere("Foot", 0.042, Vector3(0.0, -0.078, -0.02), skin, Vector3(1.0, 0.55, 1.35)))
		for toe in [-1.0, 0.0, 1.0]:
			leg.add_child(Models._sphere("Toe%d" % int(toe + 2.0), 0.012, Vector3(0.016 * toe, -0.09, -0.045), skin))

	# Kuyruk
	var tail := Models._pivot("Tail", Vector3(0.0, -0.01, -0.26))
	body.add_child(tail)
	tail.add_child(Models._cone("TailMesh", 0.025, 0.09, Vector3(0.0, 0.0, -0.04), skin))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
	return root

# --- Kurt -------------------------------------------------------------------

static func build_wolf(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Wolf"

	# Gri kurt: ince, uzun govde; acik karni, koyu sirt cizgisi, amber gozler
	var fur := Models._material(Color(clampf(0.44 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.40 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.35 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.93)
	var fur_light := Models._material(Color(0.72, 0.68, 0.60), 0.93)
	var fur_dark := Models._material(Color(0.16, 0.13, 0.11), 0.9)
	var eye_mat := Models._material(Color(0.85, 0.55, 0.10), 0.4)
	var nose_mat := Models._material(Color(0.10, 0.08, 0.07), 0.7)

	var body := Models._pivot("Body", Vector3(0.0, 0.22, 0.0))
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.15, Vector3(0.0, 0.10, -0.02), fur, Vector3(0.95, 0.72, 1.6)))
	body.add_child(Models._sphere("Chest", 0.115, Vector3(0.0, 0.085, 0.17), fur_light, Vector3(0.9, 0.75, 1.0)))
	body.add_child(Models._sphere("Belly", 0.10, Vector3(0.0, 0.055, 0.0), fur_light, Vector3(0.85, 0.6, 1.3)))
	body.add_child(Models._sphere("Rump", 0.12, Vector3(0.0, 0.105, -0.22), fur, Vector3(0.9, 0.75, 1.0)))
	# Sirt ustu koyu cizgi
	body.add_child(Models._sphere("Dorsal", 0.10, Vector3(0.0, 0.155, -0.05), fur_dark, Vector3(0.8, 0.35, 1.5)))

	var head := Models._pivot("Head", Vector3(0.0, 0.24, 0.26))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.095, Vector3.ZERO, fur, Vector3(0.95, 0.9, 1.05)))
	head.add_child(Models._sphere("Muzzle", 0.055, Vector3(0.0, -0.035, 0.105), fur_light, Vector3(0.8, 0.65, 1.25)))
	head.add_child(Models._sphere("Nose", 0.02, Vector3(0.0, -0.015, 0.165), nose_mat, Vector3(1.0, 0.75, 0.9)))
	# Amber gozler
	head.add_child(Models._sphere("EyeL", 0.017, Vector3(0.04, 0.02, 0.075), eye_mat))
	head.add_child(Models._sphere("EyeR", 0.017, Vector3(-0.04, 0.02, 0.075), eye_mat))

	# Uzun sivri kulaklar
	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.058 * side, 0.07, -0.005))
		ear.rotation = Vector3(-0.1, 0.0, 0.22 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.024, 0.15, Vector3(0.0, 0.07, 0.0), fur))
		ear.add_child(Models._capsule("EarInner", 0.013, 0.1, Vector3(0.0, 0.065, 0.01), fur_dark))

	# On bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.09 * side, 0.06, 0.13))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.034, 0.12, Vector3(0.0, -0.01, 0.0), fur))
		leg.add_child(Models._capsule("Shin", 0.026, 0.12, Vector3(0.0, -0.08, 0.005), fur_light))
		leg.add_child(Models._sphere("Paw", 0.034, Vector3(0.0, -0.145, 0.01), fur_dark, Vector3(1.0, 0.5, 1.4)))

	# Arka bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.1 * side, 0.07, -0.15))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.04, 0.13, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(Models._capsule("Shin", 0.028, 0.11, Vector3(0.0, -0.085, 0.0), fur_light))
		leg.add_child(Models._sphere("Paw", 0.036, Vector3(0.0, -0.14, -0.005), fur_dark, Vector3(1.0, 0.5, 1.4)))

	# Gur, asagi sarkan kurt kuyrugu
	var tail := Models._pivot("Tail", Vector3(0.0, 0.15, -0.24))
	tail.rotation.x = -0.5
	body.add_child(tail)
	tail.add_child(Models._capsule("TailBase", 0.038, 0.17, Vector3(0.0, 0.02, -0.04), fur))
	var tip := Models._pivot("TailTip", Vector3(0.0, 0.05, -0.12))
	tip.rotation.x = 0.6
	tail.add_child(tip)
	tip.add_child(Models._capsule("TailCurl", 0.032, 0.13, Vector3(0.0, 0.0, -0.05), fur_dark))
	tip.add_child(Models._sphere("TailTuft", 0.038, Vector3(0.0, 0.0, -0.1), fur_light, Vector3(1.0, 1.0, 1.3)))

	root.scale = Vector3.ONE * rng.randf_range(0.95, 1.15)
	return root

# --- Yaban köpeği ------------------------------------------------------------

static func build_wild_dog(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "WildDog"

	# Yaban köpeği: koyu, yalayan, deri postlu; tasmasiz, tüyleri düşük
	var fur := Models._material(Color(clampf(0.30 + rng.randf_range(-0.05, 0.05), 0.0, 1.0), clampf(0.24 + rng.randf_range(-0.04, 0.04), 0.0, 1.0), clampf(0.19 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)), 0.95)
	var fur_light := Models._material(Color(0.45, 0.38, 0.30), 0.95)
	var nose_mat := Models._material(Color(0.08, 0.06, 0.05), 0.75)
	var eye_mat := Models._material(Color(0.9, 0.85, 0.75), 0.35)

	var body := Models._pivot("Body", Vector3(0.0, 0.18, 0.0))
	root.add_child(body)

	body.add_child(Models._sphere("Torso", 0.14, Vector3(0.0, 0.09, -0.02), fur, Vector3(0.95, 0.7, 1.55)))
	body.add_child(Models._sphere("Belly", 0.09, Vector3(0.0, 0.05, 0.0), fur_light, Vector3(0.85, 0.6, 1.3)))
	body.add_child(Models._sphere("Rump", 0.115, Vector3(0.0, 0.1, -0.2), fur, Vector3(0.9, 0.75, 1.0)))
	# Kaburga kemikleri (deri postu)
	for i in 3:
		body.add_child(Models._sphere("Rib%d" % i, 0.085, Vector3(0.0, 0.12, -0.08 + float(i) * 0.09), fur_light, Vector3(0.7, 0.5, 1.0)))

	var head := Models._pivot("Head", Vector3(0.0, 0.23, 0.24))
	body.add_child(head)
	head.add_child(Models._sphere("HeadMesh", 0.09, Vector3.ZERO, fur, Vector3(1.0, 0.9, 1.0)))
	head.add_child(Models._sphere("Muzzle", 0.05, Vector3(0.0, -0.03, 0.1), fur_light, Vector3(0.8, 0.65, 1.2)))
	head.add_child(Models._sphere("Nose", 0.02, Vector3(0.0, -0.012, 0.155), nose_mat, Vector3(1.0, 0.75, 0.9)))
	head.add_child(Models._sphere("EyeL", 0.016, Vector3(0.038, 0.015, 0.07), eye_mat))
	head.add_child(Models._sphere("EyeR", 0.016, Vector3(-0.038, 0.015, 0.07), eye_mat))

	# Sarkik kulaklar
	for side in [1.0, -1.0]:
		var ear := Models._pivot("EarL" if side > 0.0 else "EarR", Vector3(0.055 * side, 0.06, -0.005))
		ear.rotation = Vector3(0.15, 0.0, 0.45 * side)
		head.add_child(ear)
		ear.add_child(Models._capsule("EarMesh", 0.026, 0.11, Vector3(0.008 * side, -0.02, 0.0), fur))

	# On bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegFL" if side > 0.0 else "LegFR", Vector3(0.085 * side, 0.06, 0.12))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.032, 0.11, Vector3(0.0, -0.01, 0.0), fur))
		leg.add_child(Models._capsule("Shin", 0.025, 0.11, Vector3(0.0, -0.075, 0.005), fur_light))
		leg.add_child(Models._sphere("Paw", 0.032, Vector3(0.0, -0.135, 0.01), fur_light, Vector3(1.0, 0.5, 1.4)))

	# Arka bacaklar
	for side in [1.0, -1.0]:
		var leg := Models._pivot("LegBL" if side > 0.0 else "LegBR", Vector3(0.095 * side, 0.065, -0.14))
		body.add_child(leg)
		leg.add_child(Models._capsule("Thigh", 0.038, 0.12, Vector3(0.0, -0.02, -0.01), fur))
		leg.add_child(Models._capsule("Shin", 0.027, 0.10, Vector3(0.0, -0.08, 0.0), fur_light))
		leg.add_child(Models._sphere("Paw", 0.034, Vector3(0.0, -0.135, -0.005), fur_light, Vector3(1.0, 0.5, 1.4)))

	# Ince, kirik kuyruk
	var tail := Models._pivot("Tail", Vector3(0.0, 0.14, -0.22))
	tail.rotation.x = -0.9
	body.add_child(tail)
	tail.add_child(Models._capsule("TailBase", 0.028, 0.13, Vector3(0.0, 0.03, -0.03), fur))
	var tip := Models._pivot("TailTip", Vector3(0.0, 0.07, -0.09))
	tip.rotation.x = 0.9
	tail.add_child(tip)
	tip.add_child(Models._capsule("TailCurl", 0.022, 0.1, Vector3(0.0, 0.01, -0.04), fur_light))

	root.scale = Vector3.ONE * rng.randf_range(0.85, 1.0)
	return root
