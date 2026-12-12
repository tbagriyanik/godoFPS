shader_type spatial;

// Çatı kiremit dokusu.
// Ölçek mesh UV'sine değil dünya koordinatına bağlıdır (metrik).
// tiles_u / tiles_v: metre başına kiremit sayısı.

uniform vec3 tile_color : source_color = vec3(0.72, 0.18, 0.12);
uniform vec3 grout_color : source_color = vec3(0.28, 0.10, 0.07);
uniform float tiles_u : hint_range(0.5, 40.0) = 3.0;
uniform float tiles_v : hint_range(0.5, 40.0) = 3.0;
uniform float grout : hint_range(0.01, 0.2) = 0.06;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Yüzeyin normaline dik iki teğet eksen: eğimli çatıda kiremitler
	// çatı eğimine göre düzgün dağılır (dünya XZ düzlemi kullanılsaydı
	// eğim yönünde kiremitler sıkışırdı).
	vec3 nrm = normalize(world_normal);
	vec3 t1 = cross(nrm, vec3(0.0, 1.0, 0.0));
	if (length(t1) < 0.001) {
		t1 = cross(nrm, vec3(1.0, 0.0, 0.0));
	}
	t1 = normalize(t1);
	vec3 t2 = normalize(cross(nrm, t1));
	vec2 uv = vec2(dot(world_pos, t1), dot(world_pos, t2));
	uv *= vec2(tiles_u, tiles_v);

	float row = floor(uv.y);
	uv.x += step(0.5, fract(row * 0.5)) * 0.5;
	vec2 f = fract(uv);
	vec2 edge = smoothstep(vec2(0.0), vec2(grout), f) * smoothstep(vec2(0.0), vec2(grout), 1.0 - f);
	float mask = edge.x * edge.y;
	float n_hash = fract(sin(dot(floor(uv), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = mix(tile_color * (0.85 + 0.2 * n_hash), grout_color, 1.0 - mask);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
