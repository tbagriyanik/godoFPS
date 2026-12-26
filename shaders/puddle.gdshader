shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 water_color : source_color = vec4(0.06, 0.09, 0.12, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float reflect_alpha : hint_range(0.0, 1.0) = 0.9;
uniform float softness : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float mask = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	// Bakis açısı düşükken yansıma artar (Fresnel)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = water_color.rgb;
	METALLIC = 0.0;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = mix(base_alpha, reflect_alpha, fres) * mask;
}
