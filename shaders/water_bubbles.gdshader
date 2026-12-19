shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 bubble_color : source_color = vec4(0.85, 0.92, 1.00, 0.50);
uniform vec4 bubble_rim : source_color = vec4(1.00, 1.00, 1.00, 0.90);
uniform float bubble_speed : hint_range(0.0, 5.0) = 2.0;
uniform float bubble_wobble : hint_range(0.0, 1.0) = 0.5;
uniform float bubble_shine : hint_range(0.0, 1.0) = 0.8;

varying vec3 world_pos;

void vertex() {
	// Kabuk titreşimi ve hafif yukarı doğru hareket (su altı kabarcığı).
	float t = TIME * bubble_speed;
	VERTEX.y += sin(VERTEX.y * 4.0 + t) * bubble_wobble * 0.06;
	VERTEX.x += cos(VERTEX.y * 3.0 + t * 0.7) * bubble_wobble * 0.04;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal_vec = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);

	// Cam kabuğu gibi kenarlarda parlaklık (rim/fresnel).
	float rim = pow(1.0 - abs(dot(normal_vec, view_dir)), 4.0);

	// Küresel parlaklık (güneş/refleksiyon noktası).
	float shine = pow(max(dot(normal_vec, normalize(vec3(0.25, 1.0, -0.55))), 0.0), 70.0);

	vec3 col = mix(bubble_color.rgb, bubble_rim.rgb, rim * 0.7);
	col = mix(col, vec3(1.0), shine * bubble_shine);

	// Alpha: orta saydam, kenarlar biraz daha görünür.
	float alpha = bubble_color.a * (0.25 + rim * 0.55);

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.9);
	ROUGHNESS = 0.15;
	METALLIC = 0.0;
	if (ALPHA < 0.01) {
		discard;
	}
}
