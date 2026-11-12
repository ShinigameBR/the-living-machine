// Concreto / estruturas: granulação procedural, marcas verticais de ferrugem
// e musgo no topo. Usado por pilares e paredes da megastrutura.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, vertex_lighting;

uniform vec2 jitter_resolution = vec2(240.0, 135.0);
uniform float jitter_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec4 tint : source_color = vec4(0.55, 0.55, 0.52, 1.0);
uniform float grime : hint_range(0.0, 1.0) = 0.6;
uniform float moss : hint_range(0.0, 1.0) = 0.45;

varying vec3 world_pos;
varying vec3 world_normal;

vec4 snap_position(vec4 clip) {
	vec4 snapped = clip;
	snapped.xyz = clip.xyz / clip.w;
	vec2 res = floor(jitter_resolution * (1.0 - jitter_amount));
	snapped.xy = floor(snapped.xy * res) / res;
	snapped.xyz *= clip.w;
	return snapped;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	POSITION = snap_position(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = tint.rgb;
	float grain = hash21(floor(world_pos.xz * 2.0 + world_pos.y * 1.7));
	float streak = hash21(vec2(floor(world_pos.x * 0.7), floor(world_pos.z * 0.7)));
	float drip = step(0.72, streak) * step(0.5, fract(world_pos.y * 0.08));
	col *= 0.86 + 0.22 * grain;
	col = mix(col, vec3(0.16, 0.11, 0.08), drip * grime * 0.55);
	// faixas de umidade horizontais
	col *= 0.94 + 0.10 * step(0.35, fract(world_pos.y * 0.55));
	if (world_normal.y > 0.55) {
		col = mix(col, vec3(0.09, 0.14, 0.08), step(0.35, grain) * moss);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
