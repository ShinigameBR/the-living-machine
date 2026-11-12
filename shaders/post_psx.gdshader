// Post-process PSX: dithering ordenado, quantização de cor, vinheta e
// linhas horizontais discretas. Roda numa ColorRect dentro do SubViewport.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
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
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_texture, uv).rgb;

	// dither + quantização
	ivec2 px = ivec2(mod(FRAGCOORD.xy, 4.0));
	float threshold = BAYER[px.y * 4 + px.x];
	col += (threshold - 0.5) * dither_strength / color_levels;
	col = floor(col * color_levels + 0.5) / color_levels;

	// ruído estático
	float g = fract(sin(dot(FRAGCOORD.xy + TIME * 60.0, vec2(12.9898, 78.233))) * 43758.5453);
	col += (g - 0.5) * grain_strength;

	// vinheta
	vec2 q = uv - 0.5;
	float vig = smoothstep(0.72, 0.18, length(q));
	col *= mix(1.0 - vignette_strength, 1.0, vig);

	// scanlines
	col *= 1.0 - scanline_strength * step(0.5, fract(uv.y * 240.0));

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
