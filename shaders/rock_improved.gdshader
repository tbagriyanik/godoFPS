shader_type spatial;

// Renkler MapLook.PAL_ROCK* ile aynı (ortak palet).
uniform vec3 rock_color : source_color = vec3(0.44, 0.42, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.25, 0.24, 0.23);
uniform vec3 rock_light : source_color = vec3(0.63, 0.61, 0.57);
uniform float scale : hint_range(1.0, 30.0) = 7.0;
uniform float speckle : hint_range(0.0, 1.0) = 0.5;
uniform float detail_scale : hint_range(1.0, 50.0) = 20.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.15;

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
	float n2 = noise3(p * 3.1 + 5.0);
	float mottled = smoothstep(0.3, 0.7, n * 0.7 + n2 * 0.3);
	vec3 col = mix(rock_dark, rock_color, mottled);
	col = mix(col, rock_light, smoothstep(0.65, 0.95, n2) * speckle);
	// İnce benekler
	float speck = step(0.93, hash(floor(p * 12.0)));
	col = mix(col, rock_light, speck * 0.35);
	// Detaylı yama gürültüsü (yüzey karakteri)
	float detail = noise3(p * detail_scale) * 2.0 - 1.0;
	col = mix(col, col * (1.0 + detail * detail_strength), detail_strength);
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
