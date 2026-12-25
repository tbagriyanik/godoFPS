shader_type spatial;

// Renk MapLook.PAL_LEAF ile aynı (ortak palet).
uniform vec4 base_color : source_color = vec4(0.20, 0.42, 0.22, 1.0);
uniform float wind_strength : hint_range(0.01, 0.3) = 0.12;
uniform float wind_speed : hint_range(0.1, 3.0) = 1.2;

void vertex() {
	float height_factor = clamp(VERTEX.y / 0.5, 0.0, 1.0);
	float phase = TIME * wind_speed + NODE_POSITION_WORLD.x * 0.45 + NODE_POSITION_WORLD.z * 0.31;
	VERTEX.x += sin(phase + VERTEX.y * 3.0) * wind_strength * height_factor;
	VERTEX.z += cos(phase * 0.77 + VERTEX.y * 2.0) * wind_strength * 0.75 * height_factor;
}

void fragment() {
	ALBEDO = base_color.rgb;
	ALPHA = base_color.a;
	ROUGHNESS = 0.9;
}
