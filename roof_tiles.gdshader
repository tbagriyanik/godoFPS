shader_type spatial;

uniform vec3 tile_color : source_color = vec3(0.72, 0.18, 0.12);
uniform vec3 grout_color : source_color = vec3(0.28, 0.10, 0.07);
uniform float tiles_u : hint_range(1.0, 40.0) = 10.0;
uniform float tiles_v : hint_range(1.0, 40.0) = 14.0;
uniform float grout : hint_range(0.01, 0.2) = 0.06;

void fragment() {
	vec2 uv = UV * vec2(tiles_u, tiles_v);
	float row = floor(uv.y);
	uv.x += step(0.5, fract(row * 0.5)) * 0.5;
	vec2 f = fract(uv);
	vec2 edge = smoothstep(vec2(0.0), vec2(grout), f) * smoothstep(vec2(0.0), vec2(grout), 1.0 - f);
	float mask = edge.x * edge.y;
	float n = fract(sin(dot(floor(uv), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = mix(tile_color * (0.85 + 0.2 * n), grout_color, 1.0 - mask);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
