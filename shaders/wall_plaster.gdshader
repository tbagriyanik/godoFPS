shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.82, 0.79, 0.74);
uniform vec3 line_color : source_color = vec3(0.70, 0.67, 0.62);
uniform float tile_u : hint_range(1.0, 30.0) = 6.0;
uniform float tile_v : hint_range(1.0, 30.0) = 3.0;
uniform float mortar : hint_range(0.005, 0.08) = 0.02;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV * vec2(tile_u, tile_v);
	float row = floor(uv.y);
	uv.x += step(0.5, fract(row * 0.5)) * 0.5;
	vec2 f = fract(uv);
	vec2 id = floor(uv);
	float n = hash(id);

	vec2 edge = smoothstep(vec2(0.0), vec2(mortar), f) * smoothstep(vec2(0.0), vec2(mortar), 1.0 - f);
	float brick = edge.x * edge.y;

	vec3 col = mix(base_color * (0.92 + 0.12 * n), line_color, 1.0 - brick);
	// subtle surface noise
	float grain = hash(UV * 120.0 + id) * 0.04;
	ALBEDO = col - grain;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
