// Terreno: cores por faixa de altura (vertex color), snapping PSX e
// granulação procedural. Alpha do vertex color carrega o índice da faixa.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, vertex_lighting;

uniform vec2 jitter_resolution = vec2(240.0, 135.0);
uniform float jitter_amount : hint_range(0.0, 1.0) = 0.25;
uniform float grain_scale = 1.6;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.55;

varying vec3 world_pos;
varying float band_id;

vec4 snap_position(vec4 clip) {
	vec4 snapped = clip;
	snapped.xyz = clip.xyz / clip.w;
	vec2 res = floor(jitter_resolution * (1.0 - jitter_amount));
	snapped.xy = floor(snapped.xy * res) / res;
	snapped.xyz *= clip.w;
	return snapped;
}

void vertex() {
	POSITION = snap_position(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	band_id = floor(COLOR.a * 10.0 + 0.5);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float grain = hash21(floor(world_pos.xz * grain_scale));
	float stain = hash21(floor(world_pos.xz * 0.055));
	vec3 col = COLOR.rgb;

	if (band_id > 0.5 && band_id < 2.5) {
		// areia / poeira oxidada
		col = mix(col, col * 1.18, step(0.55, grain));
	} else if (band_id > 2.5 && band_id < 3.5) {
		// campo: manchas de vegetação rasteira
		float moss = step(0.50, stain) * moss_amount;
		col = mix(col, vec3(0.075, 0.125, 0.070), moss);
		col *= 0.90 + 0.18 * grain;
	} else if (band_id > 3.5) {
		// rocha / concreto: juntas e manchas de umidade
		float seam = step(0.965, fract(world_pos.x / 6.0)) + step(0.965, fract(world_pos.z / 6.0));
		col *= 0.82 + 0.22 * grain;
		col = mix(col, col * 0.62, clamp(seam, 0.0, 1.0) * 0.6);
		col = mix(col, vec3(0.10, 0.13, 0.09), step(0.72, stain) * moss_amount * 0.5);
	}
	col *= 0.92 + 0.16 * hash21(floor(world_pos.xz * 6.0));

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
