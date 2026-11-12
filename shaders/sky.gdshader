// Céu procedural PSX: gradiente dia/noite, estrelas, sol, lua, um buraco
// negro com disco de acreção e uma megaestrutura em anel no horizonte.
// Tudo em shader de céu, sem texturas externas.
shader_type sky;
render_mode disable_fog;

uniform vec3 sun_dir = vec3(0.55, 0.55, 0.2);
uniform vec3 moon_dir = vec3(-0.55, -0.55, -0.2);
uniform float day_factor : hint_range(0.0, 1.0) = 1.0;
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float star_density : hint_range(0.0, 1.0) = 0.0;

uniform vec3 zenith_day : source_color = vec3(0.20, 0.21, 0.21);
uniform vec3 horizon_day : source_color = vec3(0.47, 0.47, 0.44);
uniform vec3 zenith_night : source_color = vec3(0.012, 0.018, 0.035);
uniform vec3 horizon_night : source_color = vec3(0.055, 0.075, 0.085);
uniform vec3 dusk_color : source_color = vec3(0.62, 0.34, 0.20);
uniform vec3 sun_color : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 moon_color : source_color = vec3(0.62, 0.74, 0.95);
uniform vec3 ring_color : source_color = vec3(0.95, 0.52, 0.24);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 star_layer(vec3 dir, float density) {
	// Grade esférica grosseira: estrelas quadradas, como num céu PSX.
	vec2 sphere = vec2(atan(dir.x, dir.z) * 34.0, acos(clamp(dir.y, -1.0, 1.0)) * 64.0);
	vec2 cell = floor(sphere);
	vec2 local = fract(sphere) - 0.5;
	float rnd = hash21(cell);
	float gate = step(1.0 - density * 0.11, rnd);
	float core = smoothstep(0.16, 0.02, length(local));
	float twinkle = 0.55 + 0.45 * sin(TIME * 1.7 + rnd * 41.0);
	// Algumas estrelas maiores e coloridas.
	float bigness = step(0.992, rnd);
	vec3 tint = mix(vec3(0.72, 0.80, 1.0), vec3(1.0, 0.83, 0.62), hash21(cell + 9.1));
	return tint * gate * core * twinkle * (0.5 + bigness * 1.6) * smoothstep(0.0, 0.16, dir.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm_cheap(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += value_noise(p) * amp;
		p = p * 2.07 + vec2(19.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

// Buraco negro em blocos: horizonte duro, anel de fótons de um pixel e um
// disco de acreção em faixas chapadas. Nada de gradiente realista: o objeto
// usa o mesmo passo quantizado do resto do jogo.
vec4 black_hole(vec3 dir, float strength) {
	if (strength <= 0.001) {
		return vec4(0.0);
	}

	vec3 center = normalize(vec3(-0.42, 0.58, -0.70));
	float dist = acos(clamp(dot(dir, center), -1.0, 1.0));
	if (dist > 0.50) {
		return vec4(0.0);
	}

	vec3 up_hint = normalize(vec3(0.02, 0.985, 0.17));
	vec3 n_disk = normalize(up_hint - center * dot(up_hint, center));
	vec3 e_x = normalize(cross(center, n_disk));
	vec3 e_y = cross(e_x, center);

	// Passo grande: cada bloco cobre vários pixels reais na resolução
	// interna, então a silhueta fica serrilhada de propósito.
	float cell = 0.0135;
	float gx = floor(dot(dir, e_x) / cell + 0.5) * cell;
	float gy = floor(dot(dir, e_y) / cell + 0.5) * cell;
	float gh = floor(dot(dir, n_disk) / cell + 0.5) * cell;
	float adist = floor(dist / cell + 0.5) * cell;

	float inc = 0.30;
	float rr = length(vec2(gx, gh / inc));
	float ring_t = clamp((rr - 0.105) / (0.335 - 0.105), 0.0, 1.0);
	float in_disk = step(0.105, rr) * step(rr, 0.335);

	// Cinco faixas planas, com falhas determinísticas para o disco parecer
	// quebrado em vez de uma elipse perfeita.
	float band = floor(ring_t * 5.0);
	float gap = step(0.16, hash21(vec2(band, 4.7)));
	vec3 disk_col =
		band < 0.5 ? vec3(1.00, 0.88, 0.55) :
		band < 1.5 ? vec3(1.00, 0.68, 0.27) :
		band < 2.5 ? vec3(0.95, 0.47, 0.15) :
		band < 3.5 ? vec3(0.72, 0.30, 0.10) :
		             vec3(0.42, 0.16, 0.07);
	// Clarões quadrados, como pixels de fogo.
	float spark = step(0.90, hash21(vec2(floor(rr / cell), floor(atan(gh, gx) * 7.0))));
	disk_col = mix(disk_col, vec3(1.15, 1.00, 0.72), spark * 0.75);

	// Doppler em dois degraus chapados.
	float dop = clamp(gx / max(rr, 0.0001), -1.0, 1.0);
	float beam = mix(0.55, 1.20, step(0.0, dop));

	// Arco de luz lenteada: uma lua crescente de blocos acima do horizonte.
	float crescent = step(abs(adist - 0.170), cell * 1.15) * step(0.0, gy) * 0.85;

	// Horizonte e anel de fótons, ambos duros.
	float horizon = step(adist, 0.083);
	float photon = step(abs(adist - 0.097), cell * 0.80) * (1.0 - horizon);

	vec3 col = vec3(0.0);
	float a = 0.0;

	// Poeira distante: pontilhado grosso em volta do disco.
	float outer = step(0.345, rr) * step(rr, 0.47) * (1.0 - horizon);
	float dots = step(0.80, hash21(vec2(floor(gx / cell), floor(gy / cell))));
	col += vec3(0.42, 0.20, 0.09) * outer * dots * 0.30;
	a = max(a, outer * dots * 0.30);

	// Disco: faixas chapadas, mais claras do lado que se aproxima.
	float disk_a = in_disk * gap;
	col = mix(col, disk_col * beam, disk_a);
	a = max(a, disk_a);

	// A metade de trás do disco some sob o horizonte, mas o arco lenteado
	// permanece visível por cima.
	col = mix(col, vec3(1.00, 0.74, 0.38), crescent * (1.0 - horizon));
	a = max(a, crescent * (1.0 - horizon));

	col = mix(col, vec3(1.00, 0.96, 0.82), photon);
	a = max(a, photon);

	// Horizonte de eventos: preto chapado, cobrindo estrelas e disco.
	col = mix(col, vec3(0.0), horizon);
	a = max(a, horizon);

	// Posterização final para casar com o céu PSX.
	col = floor(col * 5.0 + 0.5) / 5.0;

	return vec4(col * strength, clamp(a, 0.0, 1.0) * strength);
}

vec3 mega_ring(vec3 dir, float strength) {
	// Arcos de uma construção gigantesca atravessando o céu noturno.
	float azimuth = atan(dir.x, dir.z);
	float arc_a = smoothstep(0.007, 0.0, abs(dir.y - 0.18 - 0.055 * sin(azimuth * 2.0 + 0.7)));
	float arc_b = smoothstep(0.004, 0.0, abs(dir.y - 0.31 - 0.035 * sin(azimuth * 3.0 - 1.2)));
	float arc_c = smoothstep(0.003, 0.0, abs(dir.y + 0.07 - 0.03 * cos(azimuth * 2.0)));
	float spokes = smoothstep(0.0025, 0.0, abs(fract(azimuth * 5.7 + 0.15) - 0.5)) * smoothstep(0.40, 0.18, abs(dir.y - 0.2));
	vec3 silhouette = mix(vec3(0.018, 0.022, 0.028), vec3(0.10, 0.11, 0.12), step(0.4, hash21(vec2(floor(azimuth * 24.0), floor(dir.y * 50.0)))));
	return silhouette * (min(1.0, arc_a + arc_b + arc_c + spokes * 0.5)) * strength;
}

vec3 weird_planet(vec3 dir, float strength) {
	// Planeta distante com anel: o "sistema solar esquisito" da noite.
	vec3 center = normalize(vec3(0.72, 0.30, 0.44));
	float dist = acos(clamp(dot(dir, center), -1.0, 1.0));
	float disc = smoothstep(0.047, 0.044, dist);
	float rim = smoothstep(0.052, 0.046, dist) * smoothstep(0.040, 0.047, dist);
	vec3 tangent = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec3 bitangent = normalize(cross(center, tangent));
	float ring = smoothstep(0.012, 0.0, abs(dot(dir, bitangent))) *
		smoothstep(0.13, 0.055, dist) * smoothstep(0.046, 0.052, dist);
	vec3 body = mix(vec3(0.03, 0.045, 0.06), vec3(0.16, 0.14, 0.11), disc);
	body += vec3(0.35, 0.48, 0.55) * rim * 0.35;
	body += vec3(0.28, 0.30, 0.34) * ring * 0.55;
	return body * strength;
}

vec3 compute_sky(vec3 dir) {
	float up = clamp(dir.y, 0.0, 1.0);

	vec3 day = mix(horizon_day, zenith_day, smoothstep(0.0, 0.68, dir.y));
	day = mix(day, vec3(0.63, 0.62, 0.56), pow(1.0 - up, 5.0) * 0.35);
	vec3 night = mix(horizon_night, zenith_night, smoothstep(-0.02, 0.62, dir.y));
	vec3 col = mix(night, day, day_factor);

	// Crepúsculo: faixa quente encostada no horizonte.
	float dusk = dusk_factor * (0.18 + 0.82 * pow(1.0 - up, 3.5));
	col = mix(col, dusk_color * (0.32 + 0.5 * (1.0 - up)), dusk * 0.72);

	// Estrelas e objetos celestes só aparecem à noite.
	float night_sky = night_factor * smoothstep(-0.05, 0.22, dir.y);
	col += star_layer(dir, star_density) * night_sky;

	// Sol e lua.
	float sun_dot = max(dot(dir, normalize(sun_dir)), 0.0);
	float sun_disc = smoothstep(0.99955, 0.99978, sun_dot);
	float sun_glow = pow(sun_dot, 220.0) * 0.5 + pow(sun_dot, 18.0) * 0.055;
	col += sun_color * (sun_disc * 2.4 + sun_glow) * smoothstep(-0.08, 0.02, normalize(sun_dir).y);

	float moon_dot = max(dot(dir, normalize(moon_dir)), 0.0);
	float moon_disc = smoothstep(0.99972, 0.99988, moon_dot);
	float moon_glow = pow(moon_dot, 180.0) * 0.28;
	// Crateras discretas.
	vec2 moon_uv = vec2(atan(dir.x, dir.z), dir.y) * 180.0;
	float craters = 0.72 + 0.28 * step(0.45, hash21(floor(moon_uv)));
	col += moon_color * (moon_disc * 1.7 * craters + moon_glow) * night_factor * smoothstep(-0.02, 0.2, normalize(moon_dir).y);

	// Megaestrutura, buraco negro e planeta esquisito só existem no fundo da
	// noite: o sol precisa estar bem abaixo do horizonte e a noite madura.
	float sun_below = smoothstep(-0.18, -0.46, normalize(sun_dir).y);
	float deep = smoothstep(0.58, 0.95, night_factor) * sun_below;
	col += mega_ring(dir, deep * 0.9);
	vec4 hole = black_hole(dir, deep);
	col = mix(col, hole.rgb, hole.a);
	col += weird_planet(dir, deep * 0.75);

	// Quantização suave + dither de Bayer para o look PSX.
	vec2 px = floor(vec2(atan(dir.x, dir.z) * 46.0, dir.y * 120.0));
	float bayer = hash21(px);
	col = floor(col * 48.0 + bayer * 0.65) / 48.0;

	return col;
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		// Sem reflexos dependentes do céu: economiza o passe caro.
		COLOR = mix(vec3(0.012, 0.016, 0.026), vec3(0.28, 0.29, 0.27), day_factor);
	} else {
		COLOR = compute_sky(normalize(EYEDIR));
	}
}
