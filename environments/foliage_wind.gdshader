shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(0.62, 0.76, 0.70, 1.0);
uniform float movement : hint_range(0.0, 0.22) = 0.13;
uniform float height : hint_range(0.1, 8.0) = 7.1;
uniform float cutoff : hint_range(0.1, 0.9) = 0.47;

varying float canopy_tone;

void vertex() {
	float reach = pow(clamp(VERTEX.y / height, 0.0, 1.0), 2.0);
	canopy_tone = 0.82 + 0.24 * fract(sin(dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.61))) * 2194.17);
	float phase = TIME * 1.25 + dot(MODEL_MATRIX[3].xz, vec2(0.32, 0.41));
	VERTEX.xz += vec2(sin(phase), cos(phase * 0.72)) * reach * movement;
}

void fragment() {
	vec4 leaf = texture(foliage, UV);
	ALBEDO = leaf.rgb * tint.rgb * canopy_tone;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = mix(0.96, 0.82, leaf.g);
	SPECULAR = 0.16;
}
