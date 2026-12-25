shader_type spatial;
render_mode cull_disabled, unshaded;

// Renk MapLook.PAL_LEAF ile aynı (ortak palet).
uniform vec4 base_color : source_color = vec4(0.20, 0.42, 0.22, 1.0);
uniform float wind_strength : hint_range(0.01, 0.5) = 0.15;
uniform float wind_speed : hint_range(0.1, 3.0) = 1.3;
uniform float wind_variation : hint_range(0.0, 1.0) = 0.3;
uniform float fade_start : hint_range(10.0, 200.0) = 60.0;
uniform float fade_end : hint_range(20.0, 400.0) = 100.0;
// MultiMesh.instance_color() değerlerini albedo ile çarpar. Aynı mesh'i tek
// çizim çağrısında farklı yeşil tonlarıyla kullanmayı sağlar.
uniform bool use_instance_color = false;

varying float v_fade;

void vertex() {
	float height_factor = clamp(VERTEX.y / 0.6, 0.0, 1.0);
	// Ana rüzgar dalgası
	float phase = TIME * wind_speed + NODE_POSITION_WORLD.x * 0.45 + NODE_POSITION_WORLD.z * 0.31;
	// İkincil dalga (daha hızlı, daha az)
	float phase2 = TIME * (wind_speed * 1.7) + NODE_POSITION_WORLD.x * 0.2 + NODE_POSITION_WORLD.z * 0.15;
	VERTEX.x += sin(phase + VERTEX.y * 3.0) * wind_strength * height_factor;
	VERTEX.z += cos(phase * 0.77 + VERTEX.y * 2.0) * wind_strength * 0.75 * height_factor;
	// Varyasyonlu sallanma
	VERTEX.x += sin(phase2 + VERTEX.y * 5.0) * wind_strength * wind_variation * 0.5 * height_factor;
	VERTEX.z += cos(phase2 * 0.9 + VERTEX.y * 3.0) * wind_strength * wind_variation * 0.4 * height_factor;

	// Mesafeye dayalı opacity fade
	float dist = distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	v_fade = smoothstep(fade_start, fade_end, dist);
}

void fragment() {
	vec3 color = base_color.rgb;
	if (use_instance_color) {
		color *= COLOR.rgb;
	}
	ALBEDO = color;
	ALPHA = base_color.a * (1.0 - v_fade);
	ROUGHNESS = 0.9;
	if (ALPHA < 0.05) {
		discard;
	}
}
