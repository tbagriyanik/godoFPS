shader_type spatial;

uniform vec3 bark_color : source_color = vec3(0.35, 0.25, 0.18);
uniform vec3 bark_dark : source_color = vec3(0.20, 0.14, 0.10);
uniform vec3 bark_light : source_color = vec3(0.55, 0.42, 0.30);
uniform float scale : hint_range(1.0, 30.0) = 8.0;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.4;
uniform float detail_scale : hint_range(1.0, 50.0) = 25.0;

varying vec3 world_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453123);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash(i);
	float n100 = hash(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_pos * scale;
	float n = noise3(p);
	float n2 = noise3(p * 2.5 + 3.0);
	float mottled = smoothstep(0.3, 0.7, n * 0.7 + n2 * 0.3);
	vec3 col = mix(bark_dark, bark_color, mottled);
	col = mix(col, bark_light, smoothstep(0.6, 0.95, n2) * 0.4);
	// Kabuk çatlakları
	float crack = step(0.92 + crack_strength * 0.05, hash(floor(p * 15.0)));
	col = mix(col, bark_dark, crack * 0.5);
	// Detaylı yama gürültüsü
	float detail = noise3(p * detail_scale) * 2.0 - 1.0;
	col = mix(col, col * (1.0 + detail * 0.1), 0.1);
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
