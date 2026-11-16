// Itens / núcleos: emissivo, sem iluminação, com pulso lento.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 glow_color : source_color = vec4(0.85, 0.62, 0.22, 1.0);
uniform float pulse_speed = 1.5;
uniform float pulse_min = 0.68;
uniform float glow_boost = 1.4;

vec4 snap_position(vec4 clip) {
	vec4 snapped = clip;
	snapped.xyz = clip.xyz / clip.w;
	vec2 res = vec2(200.0, 112.0);
	snapped.xy = floor(snapped.xy * res) / res;
	snapped.xyz *= clip.w;
	return snapped;
}

void vertex() {
	POSITION = snap_position(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	float pulse = pulse_min + (1.0 - pulse_min) * (0.5 + 0.5 * sin(TIME * pulse_speed));
	ALBEDO = glow_color.rgb * pulse * glow_boost;
}
