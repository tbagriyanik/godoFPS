shader_type spatial;

// Ev duvarı sıva dokusu.
// Doku ölçeği mesh'in UV'sine değil DÜNYA koordinatına bağlıdır: böylece
// 10 m'lik duvar ile 1 m'lik pervazın tuğla boyutu aynı görünür.
// tile_u / tile_v: metre başına tuğla sayısı (yatay / dikey).

uniform vec3 base_color : source_color = vec3(0.82, 0.79, 0.74);
uniform vec3 line_color : source_color = vec3(0.70, 0.67, 0.62);
uniform float tile_u : hint_range(0.5, 30.0) = 2.2;
uniform float tile_v : hint_range(0.5, 30.0) = 4.4;
uniform float mortar : hint_range(0.005, 0.08) = 0.02;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	// Yüzeyin normaline dik iki teğet eksen: tuğla satırları her duvarda
	// yatay kalır, boyut ise dünya metreleriyle ölçülür.
	vec3 nrm = normalize(world_normal);
	vec3 t1 = cross(nrm, vec3(0.0, 1.0, 0.0));
	if (length(t1) < 0.001) {
		t1 = cross(nrm, vec3(1.0, 0.0, 0.0));
	}
	t1 = normalize(t1);
	vec3 t2 = normalize(cross(nrm, t1));
	vec2 uv = vec2(dot(world_pos, t1), dot(world_pos, t2));
	uv *= vec2(tile_u, tile_v);

	float row = floor(uv.y);
	uv.x += step(0.5, fract(row * 0.5)) * 0.5;
	vec2 f = fract(uv);
	vec2 id = floor(uv);
	float n_hash = hash(id);

	vec2 edge = smoothstep(vec2(0.0), vec2(mortar), f) * smoothstep(vec2(0.0), vec2(mortar), 1.0 - f);
	float brick = edge.x * edge.y;

	vec3 col = mix(base_color * (0.92 + 0.12 * n_hash), line_color, 1.0 - brick);
	// subtle surface noise
	float grain = hash(world_pos.xz * 120.0 + id) * 0.04;
	ALBEDO = col - grain;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
