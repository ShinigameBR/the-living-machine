// Pós-process leve da interface. Roda no CanvasGroup da HUD, então afeta
// apenas o desenho 2D da interface: o mundo 3D continua com o post-process
// próprio no SubViewportContainer. A passada é curta (sem vinheta nem grão),
// mas com dither e quantização fortes o bastante para a UI ler como PSX sem
// sacrificar a leitura dos textos pequenos.
//
// No renderizador Compatibility o CanvasGroup entrega o conteúdo dos filhos
// pelo backbuffer: é preciso ler com hint_screen_texture/SCREEN_UV (TEXTURE
// vem branco) e desfazer o alpha pré-multiplicado antes de quantizar.
shader_type canvas_item;
render_mode unshaded;

uniform float color_levels : hint_range(8.0, 64.0) = 10.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 1.30;
uniform float scanline_strength : hint_range(0.0, 0.2) = 0.17;
// Grade lógica da tela; mantém o padrão de dither/scanlines alinhado ao mundo.
uniform vec2 grid_size = vec2(426.0, 240.0);
uniform sampler2D group_texture : hint_screen_texture, repeat_disable, filter_nearest;

const float BAYER[16] = float[16](
	0.0, 0.5, 0.125, 0.625,
	0.75, 0.25, 0.875, 0.375,
	0.1875, 0.6875, 0.0625, 0.5625,
	0.9375, 0.4375, 1.0, 0.8125
);

void fragment() {
	vec4 col = textureLod(group_texture, SCREEN_UV, 0.0);
	if (col.a > 0.0001) {
		col.rgb /= col.a;
	}
	vec2 grid_px = SCREEN_UV * grid_size;

	// dither + quantização
	ivec2 px = ivec2(mod(floor(grid_px), 4.0));
	float threshold = BAYER[px.y * 4 + px.x];
	col.rgb += (threshold - 0.5) * dither_strength / color_levels;
	col.rgb = floor(col.rgb * color_levels + 0.5) / color_levels;

	// scanlines discretas, alinhadas à grade lógica (não ao pixel físico)
	col.rgb *= 1.0 - scanline_strength * mod(floor(grid_px.y), 2.0);

	COLOR = vec4(clamp(col.rgb, 0.0, 1.0), col.a);
}
