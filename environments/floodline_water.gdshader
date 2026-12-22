shader_type spatial;
render_mode cull_back;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wave_a = sin(world_position.x * 0.27 + world_position.z * 0.44 + TIME * 0.62);
	float wave_b = sin(world_position.x * 0.54 - world_position.z * 0.31 - TIME * 0.41);
	float ripple = 0.5 + 0.25 * (wave_a + wave_b);
	ALBEDO = mix(vec3(0.035, 0.106, 0.15), vec3(0.10, 0.21, 0.26), ripple);
	ROUGHNESS = mix(0.42, 0.68, ripple);
	SPECULAR = 0.42;
	NORMAL_MAP = vec3(0.5 + wave_a * 0.031, 0.5 + wave_b * 0.038, 1.0);
}
