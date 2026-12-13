shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_alpha_prepass;

uniform vec4 water_color : source_color = vec4(0.15, 0.35, 0.55, 0.5);
uniform float wave_speed : hint_range(0.1, 3.0) = 1.0;
uniform float wave_scale : hint_range(0.01, 1.0) = 0.15;
uniform float wave_height : hint_range(0.0, 0.5) = 0.08;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.7;
uniform float foam_strength : hint_range(0.0, 1.0) = 0.3;
uniform float refraction_strength : hint_range(0.0, 1.0) = 0.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

void vertex() {
	// Dalga animasyonu
	float phase = TIME * wave_speed + NODE_POSITION_WORLD.x * 0.5 + NODE_POSITION_WORLD.z * 0.3;
	VERTEX.y += sin(phase + VERTEX.x * wave_scale) * wave_height * 0.5;
	VERTEX.y += cos(phase * 0.7 + VERTEX.z * wave_scale) * wave_height * 0.5;
}

void fragment() {
	vec2 uv = UV;
	float n = noise(uv * 8.0 + TIME * 0.5);
	float n2 = noise(uv * 16.0 + TIME * 1.0);
	// Su renk karışımı - daha şeffaf renk
	vec3 col = water_color.rgb;
	col = mix(col, col * 1.1, n * 0.2);
	col = mix(col, vec3(0.8, 0.9, 1.0), n2 * foam_strength * 0.4);
	// Yansıma simülasyonu (cam direction'a göre) - daha gerçekçi
	float view_dot = abs(dot(NORMAL, -normalize(CAMERA_MATRIX[2].xyz)));
	col = mix(col, col * 1.1, view_dot * reflection_strength * 0.35);
	// Refraction simulation - su üzerinden görünen derinlik efekti
	float refraction = view_dot * refraction_strength * 0.2;
	col = mix(col, vec3(0.1, 0.25, 0.45), refraction);
	// Alpha: daha şeffaf su (0.5 base, dalga ile varyans)
	ALPHA = water_color.a * (0.5 + n * 0.2);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	// Daha zachırtılı alpha kırpma - daha akıcı geçişler
	if (ALPHA < 0.05) {
		discard;
	}
}
