shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 steam_color : source_color = vec4(0.85, 0.88, 0.92, 0.55);
uniform vec4 steam_tint : source_color = vec4(0.55, 0.60, 0.70, 0.35);
uniform float steam_speed : hint_range(0.1, 3.0) = 0.8;
uniform float steam_scale : hint_range(0.01, 1.0) = 0.4;
uniform float steam_rise : hint_range(0.0, 3.0) = 1.5;
uniform float steam_spread : hint_range(0.0, 1.0) = 0.7;
uniform float steam_dissipate : hint_range(0.0, 1.0) = 0.8;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

varying vec3 world_pos;

void vertex() {
	// Buhar yukarı doğru yükselir, genişler ve hafifçe sallanır.
	float t = TIME * steam_speed;
	VERTEX.y += TIME * steam_rise * 0.6;
	float sway = sin(VERTEX.x * steam_scale + t) * steam_spread * 0.35
		+ cos(VERTEX.z * steam_scale + t * 0.7) * steam_spread * 0.35;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.5;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * steam_speed;

	// Sis/buhar gürültüsü: bulut gibi dalgalı kenarlar.
	float n = noise(uv * steam_scale * 5.0 + vec2(t * 0.25, t * 0.15));
	float n2 = noise(uv * steam_scale * 10.0 + vec2(t * 0.5, t * 0.3));

	// Şekil: merkezi yoğun, kenarlara doğru ince; yukarı doğru erir (dissipate).
	float shape = 1.0 - length(uv - vec2(0.5)) * 2.1;
	shape = clamp(shape + n * 0.45 + n2 * 0.2, 0.0, 1.0);
	float fade = 1.0 - uv.y;
	float alpha = shape * fade * steam_color.a * (0.45 + n * 0.45) * (1.0 - steam_dissipate * uv.y * 0.6);

	vec3 col = mix(steam_tint.rgb, steam_color.rgb, 0.6 + n * 0.3);
	col = mix(col, vec3(1.0), n2 * 0.25);

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	if (ALPHA < 0.01) {
		discard;
	}
}
