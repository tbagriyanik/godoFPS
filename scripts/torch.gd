class_name Torch
extends Node3D

## Görünür meşale: ahşap sap + bez başlık + alev (emissive koniler) +
## titreşen sıcak ışık + kıvılcım parçacıkları.
##
## Kullanım:
##   var torch := Torch.new()
##   torch.position = Vector3(...)
##   torch.rotation_degrees = Vector3(-25.0, 90.0, 0.0)  # duvardan eğik
##   parent.add_child(torch)
##
## Işık gölge üretmez (Forward+ omni gölgesi pahalı); alev emissive çizilir
## ve titreme sinüs toplamıyla yapılır, bu yüzden onlarca meşale ucuza çalışır.

## Alevin dış maddesi (titreme sırasında ölçeklenir).
var flame_root: Node3D = null
var light: OmniLight3D = null
var embers: GPUParticles3D = null

var _base_energy: float = 1.7
var _phase: float = 0.0
var _t: float = 0.0

## Meşaleyi kurar. energy: ışık şiddeti, radius: ışık menzili (m).
## Duvar meşalesi için 1.5-1.9 / 6-8 iyi değerlerdir.
func setup(energy: float = 1.7, radius: float = 7.0) -> void:
	_base_energy = energy
	_phase = randf() * TAU

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.30, 0.17, 0.08)
	wood_mat.roughness = 0.95

	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.13, 0.10, 0.08)
	cloth_mat.roughness = 1.0

	# Sap: yerel +Y yukarı bakar; duvara monte edildiğinde dışarı eğilir.
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.026
	hm.bottom_radius = 0.036
	hm.height = 0.62
	hm.radial_segments = 8
	hm.material = wood_mat
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.31, 0.0)
	add_child(handle)

	# Bez başlık (yakıt): sapın tepesinde kalınlaşma
	var head_wrap := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.075
	wm.bottom_radius = 0.055
	wm.height = 0.16
	wm.radial_segments = 10
	wm.material = cloth_mat
	head_wrap.mesh = wm
	head_wrap.position = Vector3(0.0, 0.66, 0.0)
	add_child(head_wrap)

	# Alev: dış turuncu koni + iç sarı koni + kor çekirdeği
	flame_root = Node3D.new()
	flame_root.name = "Flame"
	flame_root.position = Vector3(0.0, 0.72, 0.0)
	add_child(flame_root)

	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(1.0, 0.45, 0.08, 0.9)
	outer_mat.emission_enabled = true
	outer_mat.emission = Color(1.0, 0.35, 0.03)
	outer_mat.emission_energy_multiplier = 2.6
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var outer := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = 0.0
	om.bottom_radius = 0.1
	om.height = 0.34
	om.radial_segments = 10
	om.material = outer_mat
	outer.mesh = om
	outer.position = Vector3(0.0, 0.17, 0.0)
	flame_root.add_child(outer)

	var inner_mat := StandardMaterial3D.new()
	inner_mat.albedo_color = Color(1.0, 0.9, 0.45, 0.95)
	inner_mat.emission_enabled = true
	inner_mat.emission = Color(1.0, 0.82, 0.3)
	inner_mat.emission_energy_multiplier = 3.4
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = 0.0
	im.bottom_radius = 0.055
	im.height = 0.2
	im.radial_segments = 8
	im.material = inner_mat
	inner.mesh = im
	inner.position = Vector3(0.0, 0.1, 0.0)
	flame_root.add_child(inner)

	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.055
	cm.height = 0.11
	cm.radial_segments = 8
	cm.rings = 4
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.95, 0.7)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.8, 0.35)
	core_mat.emission_energy_multiplier = 4.0
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = core_mat
	core.mesh = cm
	core.position = Vector3(0.0, 0.06, 0.0)
	flame_root.add_child(core)

	# Titreyen sıcak ışık (gölge yok: ucuz ve mağarada yeterli)
	light = OmniLight3D.new()
	light.name = "TorchLight"
	light.light_color = Color(1.0, 0.62, 0.28)
	light.light_energy = _base_energy
	light.omni_range = radius
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.75, 0.0)
	add_child(light)

	# Kıvılcımlar: az sayıda, kısa ömürlü (onlarca meşalede bile ucuz)
	embers = GPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 6
	embers.lifetime = 1.1
	embers.randomness = 0.6
	embers.emitting = true
	embers.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.6), Vector3(1.2, 2.2, 1.2))
	embers.position = Vector3(0.0, 0.8, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0.0, 0.35, 0.0)
	pm.scale_min = 0.4
	pm.scale_max = 0.9
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.95))
	fade.add_point(Vector2(0.55, 0.6))
	fade.add_point(Vector2(1.0, 0.0))
	var fade_tex := CurveTexture.new()
	fade_tex.curve = fade
	pm.alpha_curve = fade_tex
	pm.color = Color(1.0, 0.66, 0.24)
	embers.process_material = pm
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.016
	ember_mesh.height = 0.032
	ember_mesh.radial_segments = 5
	ember_mesh.rings = 3
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.7, 0.3)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.6, 0.2)
	ember_mat.emission_energy_multiplier = 3.0
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	ember_mesh.material = ember_mat
	embers.draw_pass_1 = ember_mesh
	add_child(embers)

## Meşaleler statik olduğu için her karede yalnızca hafif dalgalanma
## hesaplanır; uzak meşaleler de ucuz kalsın diye ek iş yapılmaz.
func _process(delta: float) -> void:
	_t += delta
	if light:
		# İki farklı frekanslı sinüs + hafif gürültü: doğal alev titreşimi.
		var f := 0.86 + 0.12 * sin(_t * 11.7 + _phase) + 0.06 * sin(_t * 23.3 + _phase * 1.7)
		light.light_energy = _base_energy * f
	if flame_root:
		var s := 1.0 + 0.09 * sin(_t * 9.1 + _phase) + 0.05 * sin(_t * 19.7 + _phase * 0.7)
		flame_root.scale = Vector3(s, 1.0 + (s - 1.0) * 1.4, s)
