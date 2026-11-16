// Post-process PSX aplicado ao SubViewportContainer do mundo. Lê a textura
// interna de 426×240 e nunca toca na HUD, que é desenhada na janela raiz em
// resolução nativa para manter os textos pequenos legíveis.
shader_type canvas_item;

uniform vec2 source_size = vec2(426.0, 240.0);
uniform float color_levels : hint_range(4.0, 64.0) = 28.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 0.7;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float scanline_strength : hint_range(0.0, 0.4) = 0.05;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.02;

const float BAYER[16] = float[16](
	0.0, 0.5, 0.125, 0.625,
	0.75, 0.25, 0.875, 0.375,
	0.1875, 0.6875, 0.0625, 0.5625,
	0.9375, 0.4375, 1.0, 0.8125
);

void fragment() {
	vec2 uv = UV;
	vec3 col = texture(TEXTURE, uv).rgb;
	vec2 source_px = uv * source_size;

	// dither + quantização no grid interno de 426×240
	ivec2 px = ivec2(mod(source_px, 4.0));
	float threshold = BAYER[px.y * 4 + px.x];
	col += (threshold - 0.5) * dither_strength / color_levels;
	col = floor(col * color_levels + 0.5) / color_levels;

	// Ruído fixo por pixel. Antes ele andava com o tempo e a tela inteira
	// cintilava; agora acompanha a grade interna e some quando o pixel muda.
	float g = fract(sin(dot(source_px, vec2(12.9898, 78.233))) * 43758.5453);
	col += (g - 0.5) * grain_strength;

	// vinheta
	vec2 q = uv - 0.5;
	float vig = smoothstep(0.72, 0.18, length(q));
	col *= mix(1.0 - vignette_strength, 1.0, vig);

	// scanlines
	col *= 1.0 - scanline_strength * mod(floor(source_px.y), 2.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
