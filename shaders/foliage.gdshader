shader_type spatial;

// Renkler MapLook.PAL_LEAF* ile aynı (ortak palet).
uniform vec3 leaf_color : source_color = vec3(0.20, 0.42, 0.22);
uniform vec3 leaf_dark : source_color = vec3(0.09, 0.24, 0.10);
uniform vec3 leaf_light : source_color = vec3(0.44, 0.58, 0.26);
uniform float clumps : hint_range(2.0, 24.0) = 9.0;

void vertex() {
	float height_factor = clamp(VERTEX.y / 1.8, 0.0, 1.0);
	float phase = TIME * 1.25 + NODE_POSITION_WORLD.x * 0.35 + NODE_POSITION_WORLD.z * 0.22;
	VERTEX.x += sin(phase + VERTEX.y * 1.7) * 0.10 * height_factor;
	VERTEX.z += cos(phase * 0.83 + VERTEX.y) * 0.08 * height_factor;
}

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

void fragment() {
	vec2 uv = UV * vec2(clumps, clumps * 0.6);
	float n = noise(uv);
	float n2 = noise(uv * 2.7 + 3.1);
	float clump = smoothstep(0.25, 0.75, n * 0.65 + n2 * 0.35);
	vec3 col = mix(leaf_dark, leaf_color, clump);
	col = mix(col, leaf_light, smoothstep(0.6, 0.95, n2) * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
