// Água tóxica: superfície escura, ondulada, pixelada e com ondas
// circulares quando o corpo entra ou se move. O plano acompanha o jogador.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_disabled, unshaded;

uniform vec3 shallow_color : source_color = vec3(0.055, 0.085, 0.078);
uniform vec3 deep_color : source_color = vec3(0.020, 0.035, 0.035);
uniform vec3 foam_color : source_color = vec3(0.30, 0.46, 0.36);
uniform float wave_height = 0.09;
uniform float alpha : hint_range(0.0, 1.0) = 0.78;
uniform vec4 ripple_0 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 ripple_1 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 ripple_2 = vec4(0.0, 0.0, 99.0, 0.0);

varying float wave;
varying vec3 world_pos;

float ripple(vec4 data, vec2 p) {
	float age = data.z;
	if (age > 2.6 || data.w <= 0.0) {
		return 0.0;
	}
	float radius = age * 6.5;
	float d = length(p - data.xy);
	float ring = exp(-pow((d - radius) / 0.55, 2.0));
	float fade = (1.0 - age / 2.6) * data.w;
	return ring * fade;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * 0.8 + wp.x * 0.28) * 0.5 + sin(TIME * 0.53 + wp.z * 0.37) * 0.5;
	VERTEX.y += w * wave_height;
	wave = w;
	world_pos = wp;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = ripple(ripple_0, p) + ripple(ripple_1, p) + ripple(ripple_2, p);
	float crest = 0.5 + wave * 0.5;
	vec3 col = mix(deep_color, shallow_color, crest);
	col += foam_color * clamp(r, 0.0, 1.0) * 0.5;
	// Manchas de toxina.
	float stain = step(0.72, fract(sin(dot(floor(p * 0.35), vec2(12.9898, 78.233))) * 43758.5453));
	col = mix(col, col * 1.45 + vec3(0.008, 0.020, 0.012), stain * 0.35);
	ALBEDO = col;
	ALPHA = clamp(alpha + r * 0.12, 0.0, 1.0);
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
