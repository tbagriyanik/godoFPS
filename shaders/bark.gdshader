shader_type spatial;

uniform vec3 bark_color : source_color = vec3(0.36, 0.23, 0.13);
uniform vec3 bark_dark : source_color = vec3(0.20, 0.12, 0.07);
uniform vec3 bark_light : source_color = vec3(0.52, 0.36, 0.21);
uniform float ridges : hint_range(4.0, 40.0) = 14.0;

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
	vec2 uv = UV;
	float n = noise(vec2(uv.x * ridges, uv.y * 3.0));
	float n2 = noise(vec2(uv.x * ridges * 2.3 + 4.0, uv.y * 9.0));
	float ridge = smoothstep(0.35, 0.65, n * 0.7 + n2 * 0.3);
	vec3 col = mix(bark_dark, bark_color, ridge);
	col = mix(col, bark_light, smoothstep(0.55, 0.9, n2) * 0.5);
	// yatay kabuk çatlakları
	float crack = smoothstep(0.02, 0.0, abs(fract(uv.y * 11.0 + n * 0.4) - 0.5) - 0.47);
	col = mix(col, bark_dark, crack * 0.35);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
