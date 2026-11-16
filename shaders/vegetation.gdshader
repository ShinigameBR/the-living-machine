// Vegetação low-poly e rochas: cores por vértice, faces planas, vento leve.
// O canal alpha do vertex color é a máscara de balanço (1 = folha, 0 = tronco
// ou pedra). O snap de vértices mantém a tremulação PSX.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, vertex_lighting;

uniform vec2 jitter_resolution = vec2(240.0, 135.0);
uniform float jitter_amount : hint_range(0.0, 1.0) = 0.16;
uniform float wind_strength = 0.075;
uniform float wind_speed = 0.75;

vec4 snap_position(vec4 clip) {
	vec4 snapped = clip;
	snapped.xyz = clip.xyz / clip.w;
	vec2 res = floor(jitter_resolution * (1.0 - jitter_amount));
	snapped.xy = floor(snapped.xy * res) / res;
	snapped.xyz *= clip.w;
	return snapped;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * wind_speed + world.x * 0.37 + world.z * 0.29);
	float wind_mask = clamp(COLOR.a, 0.0, 1.0);
	float height_factor = clamp(VERTEX.y * 0.30, 0.0, 1.0);
	VERTEX.x += sway * wind_strength * wind_mask * height_factor;
	VERTEX.z += cos(TIME * wind_speed * 0.73 + world.z * 0.41) * wind_strength * 0.55 * wind_mask * height_factor;
	POSITION = snap_position(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
