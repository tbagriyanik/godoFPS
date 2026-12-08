shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.55, 0.36, 0.20);
uniform vec3 grain_color : source_color = vec3(0.32, 0.20, 0.10);
uniform float ring_scale : hint_range(1.0, 40.0) = 8.0;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.45;
uniform float wear_strength : hint_range(0.0, 1.0) = 0.15;
uniform float detail_scale : hint_range(1.0, 50.0) = 30.0;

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
	vec2 uv = UV * vec2(1.0, 2.0);
	float n = noise(uv * 10.0);
	float rings = sin((uv.y * ring_scale + n * 2.5) * 6.28318);
	rings = rings * 0.5 + 0.5;
	float grain = mix(1.0 - grain_strength, 1.0, rings);
	float fine = noise(uv * 35.0) * 0.08;
	vec3 col = mix(grain_color, base_color, grain) + fine;
	// Yıpranma / hava etkisi detayı
	float wear = noise(uv * detail_scale) * wear_strength;
	col = mix(col, col * 0.85, wear);
	ALBEDO = col;
	ROUGHNESS = 0.8;
	METALLIC = 0.0;
}
