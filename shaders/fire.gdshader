shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 flame_color : source_color = vec4(1.00, 0.45, 0.05, 0.90);
uniform vec4 core_color : source_color = vec4(1.00, 0.90, 0.20, 1.00);
uniform vec4 spark_color : source_color = vec4(1.00, 0.70, 0.15, 0.60);
uniform float flame_speed : hint_range(0.1, 3.0) = 1.2;
uniform float flame_scale : hint_range(0.01, 1.0) = 0.5;
uniform float flame_height : hint_range(0.0, 1.0) = 0.9;
uniform float heat_shimmer : hint_range(0.0, 1.0) = 0.45;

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
	// Ateş dili şekli: yukarı doğru daralır, zamanla dalgalanır.
	float t = TIME * flame_speed;
	float h = sin(VERTEX.x * flame_scale + t) * 0.12
		+ cos(VERTEX.z * flame_scale + t * 0.8) * 0.10
		+ sin((VERTEX.x + VERTEX.z) * flame_scale * 0.5 + t * 0.4) * 0.08;
	VERTEX.y += h * flame_height;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * flame_speed;

	// Ateş gürültüsü: dilsel, eşsiz şekil.
	float n = noise(uv * flame_scale * 3.5 + vec2(t * 0.5, t * 0.35));
	float n2 = noise(uv * flame_scale * 7.0 + vec2(t * 0.9, t * 0.6));

	// Ateş silueti: ortadan kenarlara doğru daralır, yukarı doğru inceleşir.
	float shape = 1.0 - abs(uv.x - 0.5) * 1.9;
	shape = clamp(shape * (1.0 - uv.y * 0.5) + n * 0.35 + n2 * 0.15, 0.0, 1.0);

	// Yükseklik tabanlı renk: tabanda beyaz/sarı, üstte turuncu/kırmızı.
	float height = smoothstep(0.0, 1.0, uv.y);
	vec3 col = mix(core_color.rgb, flame_color.rgb, height);
	col = mix(col, vec3(1.0, 0.9, 0.4), n * 0.25); // parlak ateş dili noktaları
	col = mix(col, vec3(0.7, 0.15, 0.0), height * height * 0.3); // üstte koyu duman rengi

	// Isı sızması (heat shimmer): eğimli yüzeylerde daha parlak, cam kırılması gibi.
	vec2 gn = vec2(
		noise(uv * 2.0 + vec2(t * 0.4, 0.0)) - noise(uv * 2.0 + vec2(t * 0.4 + 0.1, 0.0)),
		noise(uv * 2.0 + vec2(0.0, t * 0.4)) - noise(uv * 2.0 + vec2(0.0, t * 0.4 + 0.1))
	) * heat_shimmer;
	vec3 normal_vec = normalize(vec3(gn.x, 1.0, gn.y));
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - abs(dot(normal_vec, view_dir)), 3.0);
	col = mix(col, vec3(1.0, 0.55, 0.1), fresnel * 0.35 * heat_shimmer);

	// Alpha: ateş silueti + kenar parlaklığı.
	float alpha = shape * flame_color.a * (0.55 + 0.35 * n + fresnel * 0.25);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	if (ALPHA < 0.02) {
		discard;
	}
}
