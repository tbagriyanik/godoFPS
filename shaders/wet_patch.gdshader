shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 wet_color : source_color = vec4(0.10, 0.14, 0.18, 0.55);
uniform float wet_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float softness : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float mask = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	float n = fract(sin(dot(floor(UV * 50.0), vec2(12.9898, 78.233))) * 43758.5453);
	mask *= 0.82 + 0.18 * n;
	ALBEDO = wet_color.rgb;
	ALPHA = wet_color.a * wet_alpha * mask;
}
