shader_type spatial;

uniform vec4 base_color : source_color;
uniform bool rear = false;
uniform float rear_limit = 0.0;
uniform float outer_x = 0.0;
uniform float inner_x = 0.0;
uniform bool head_on = false;
uniform bool braking = false;
uniform bool reversing = false;
uniform bool signal_left = false;
uniform bool signal_right = false;
uniform float night_factor = 0.0;

varying vec3 model_position;

void vertex() {
	model_position = VERTEX;
}

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.9;
	bool lamp = !rear || model_position.z < rear_limit;
	// Araç +Z'ye bakar, bu yüzden sağ taraf x<0 tarafıdır.
	bool signal_on = model_position.x < 0.0 ? signal_right : signal_left;
	if (lamp) {
		if (signal_on && abs(model_position.x) >= outer_x) {
			ALBEDO = vec3(1.0, 0.45, 0.03);
			EMISSION = vec3(2.4, 0.85, 0.02);
		} else if (rear && reversing && abs(model_position.x) <= inner_x) {
			ALBEDO = vec3(0.9, 0.95, 1.0);
			EMISSION = vec3(1.8);
		} else if (rear && braking) {
			ALBEDO = vec3(1.0, 0.12, 0.08);
			EMISSION = vec3(3.2, 0.32, 0.19);
		} else if (head_on) {
			EMISSION = rear
				? vec3(0.9, 0.08, 0.05) * 0.85 * night_factor
				: vec3(1.0, 0.96, 0.8) * (2.4 * night_factor + 0.5);
		}
	}
}
