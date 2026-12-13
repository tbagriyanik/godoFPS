shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec3 leaf_color : source_color = vec3(0.18, 0.45, 0.18);
uniform vec3 leaf_dark : source_color = vec3(0.08, 0.25, 0.09);
uniform vec3 leaf_light : source_color = vec3(0.35, 0.62, 0.25);
uniform float clumps : hint_range(2.0, 24.0) = 9.0;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.12;
uniform float wind_speed : hint_range(0.1, 3.0) = 1.25;
uniform float fade_start : hint_range(10.0, 200.0) = 80.0;
uniform float fade_end : hint_range(20.0, 400.0) = 120.0;
// MultiMesh.instance_color() tonlarını yaprak rengine katar.
uniform bool use_instance_color = false;

varying float v_fade;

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
	// Rüzgar animasyonu: yüksekliğe göre daha fazla sallanma
	float height_factor = clamp(VERTEX.y / 1.8, 0.0, 1.0);
	float phase = TIME * wind_speed + NODE_POSITION_WORLD.x * 0.35 + NODE_POSITION_WORLD.z * 0.22;
	VERTEX.x += sin(phase + VERTEX.y * 1.7) * wind_strength * 0.10 * height_factor;
	VERTEX.z += cos(phase * 0.83 + VERTEX.y) * wind_strength * 0.08 * height_factor;

	// Mesafeye dayalı opacity fade (performans için uzakta daha şeffaf)
	float dist = distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	v_fade = smoothstep(fade_start, fade_end, dist);
}

void fragment() {
	vec2 uv = UV * vec2(clumps, clumps * 0.6);
	float n = noise(uv);
	float n2 = noise(uv * 2.7 + 3.1);
	float clump = smoothstep(0.25, 0.75, n * 0.65 + n2 * 0.35);
	vec3 col = mix(leaf_dark, leaf_color, clump);
	col = mix(col, leaf_light, smoothstep(0.6, 0.95, n2) * 0.6);
	if (use_instance_color) {
		col *= COLOR.rgb;
	}
	ALBEDO = col;
	ALPHA = 1.0 - v_fade;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	// Alpha kırpma: çok şeffaf pikselleri at (performans)
	if (ALPHA < 0.05) {
		discard;
	}
}
