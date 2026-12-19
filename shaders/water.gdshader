shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 water_color : source_color = vec4(0.10, 0.30, 0.55, 0.65);
uniform vec3 deep_color : source_color = vec3(0.03, 0.16, 0.42);
uniform vec3 shallow_color : source_color = vec3(0.50, 0.80, 1.00);
uniform vec3 sky_color : source_color = vec3(0.50, 0.68, 0.92);
uniform vec3 foam_color : source_color = vec3(0.96, 0.99, 1.00);
uniform vec3 sun_color : source_color = vec3(1.00, 0.94, 0.80);
uniform vec3 sun_direction = vec3(0.50, -0.60, -0.70);
uniform float wave_speed : hint_range(0.1, 3.0) = 1.0;
uniform float wave_scale : hint_range(0.01, 1.0) = 0.15;
uniform float wave_height : hint_range(0.0, 0.5) = 0.08;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.85;
uniform float foam_strength : hint_range(0.0, 1.0) = 0.5;
uniform float refraction_strength : hint_range(0.0, 1.0) = 0.4;
uniform float specular_strength : hint_range(0.0, 2.0) = 1.5;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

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

// Dalga normali: gürültü gradienti ile su yüzeyine dalgalı normal üretilir.
vec2 wave_normal(vec2 uv, float t) {
	vec2 g = vec2(
		noise(uv * 5.0 + vec2(t * 0.6, 0.0)) - noise(uv * 5.0 + vec2(t * 0.6 + 0.12, 0.0)),
		noise(uv * 5.0 + vec2(0.0, t * 0.6)) - noise(uv * 5.0 + vec2(0.0, t * 0.6 + 0.12))
	);
	return g * normal_strength;
}

varying vec3 world_pos;

void vertex() {
	// Çok katmanlı dalga animasyonu: yüzeyde gerçekçi dalga hareketi.
	float t = TIME * wave_speed;
	float h = 0.0;
	h += sin(VERTEX.x * wave_scale + t) * wave_height * 0.5;
	h += cos(VERTEX.z * wave_scale * 0.85 - t * 0.7) * wave_height * 0.4;
	h += sin((VERTEX.x * 0.6 + VERTEX.z * 0.9) + t * 0.45) * wave_height * 0.3;
	VERTEX.y += h;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * wave_speed;

	// Yüzey normali (dalga eğimleriyle beraber)
	vec2 gn = wave_normal(uv, t);
	vec3 normal_vec = normalize(vec3(gn.x, 1.0, gn.y));

	// Kamera yönü (parçadan kamera'ya)
	vec3 view_dir = normalize(VIEW);

	// Fresnel: düz açıda şeffaf, kenar açılarında daha yansıtıcı.
	float ndv = abs(dot(normal_vec, view_dir));
	float fresnel = pow(1.0 - ndv, 3.0);

	// Ortam yansıması simülasyonu: bakış vektörünü yüzeyden yansıtırıp
	// gelen yönü gökyüzü/su degradéine eşler (ekran derinliği dokuyu gerektirmez).
	vec3 reflect_dir = reflect(-view_dir, normal_vec);
	float reflect_y = reflect_dir.y;
	vec3 reflection = mix(deep_color, sky_color, smoothstep(-0.5, 0.75, reflect_y));

	// Derinlik ipucu: su merkezi derin, kenarlar (kıyı) sığdır.
	float shore = clamp(1.0 - length(uv - vec2(0.5)) * 2.4, 0.0, 1.0);
	float depth = shore; // 1 = kıyı/sığ, 0 = derin
	vec3 base = mix(deep_color, shallow_color, depth);

	// Yansıma + temel renk karışımı
	vec3 col = mix(base, reflection, fresnel * reflection_strength);

	// Köpük: dalganın eğimli olduğu ve kıyıya yakın bölgelerde.
	float foam = pow(1.0 - ndv, 5.0) * 0.55 + (1.0 - depth) * 0.35;
	foam = clamp(foam * foam_strength, 0.0, 1.0);
	col = mix(col, foam_color, foam);

	// Güneş parıltısı (specular glint): yansıma yönü güneş yönüyle çarptıkça.
	float glint = pow(max(dot(reflect_dir, normalize(sun_direction)), 0.0), 40.0);
	col += sun_color * glint * specular_strength * 0.7;

	// Kırılma tonu: derin su daha koyu/mavi, sığ su daha açık.
	col = mix(col, col * vec3(0.55, 0.75, 1.0), depth * refraction_strength * 0.25);

	ALBEDO = col;
	ALPHA = clamp(water_color.a * mix(0.45, 0.9, depth) * (0.72 + 0.28 * fresnel), 0.0, 0.95);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	if (ALPHA < 0.02) {
		discard;
	}
}
