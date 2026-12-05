// Arte pixelada em tempo real: pixela o que está desenhado ATRÁS deste retângulo
// (lê a tela) em blocos de `pixel_size` e, se pedido, troca cada cor pela mais
// próxima da paleta. Com `dither`, antes de escolher a cor soma um padrão 4x4 (Bayer)
// por bloco: degradês viram uma trama de duas cores da paleta em vez de faixas.
// Fica por cima do que é desenhado por código; textos desenhados DEPOIS dele
// (nomes, pilhas, preços) continuam nítidos. Ver PixelArt.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float pixel_size = 3.0;
uniform bool use_palette = true;
uniform bool dither = true;
uniform float dither_strength = 0.08;
uniform int palette_size = 16;
uniform vec3 palette[16];

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

vec3 nearest(vec3 c) {
	vec3 best = palette[0];
	float best_d = 1e9;
	for (int i = 0; i < palette_size; i++) {
		vec3 d = c - palette[i];
		float dist = dot(d, d);
		if (dist < best_d) {
			best_d = dist;
			best = palette[i];
		}
	}
	return best;
}

void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / pixel_size);
	vec2 block = (cell + 0.5) * pixel_size;
	vec4 c = texture(screen_texture, block * SCREEN_PIXEL_SIZE);
	if (use_palette) {
		vec3 col = c.rgb;
		if (dither) {                       // padrão preso aos blocos, não aos pixels da tela
			ivec2 p = ivec2(mod(cell, 4.0));
			col += (BAYER[p.y * 4 + p.x] / 16.0 - 0.5) * dither_strength;
		}
		c.rgb = nearest(col);
	}
	COLOR = vec4(c.rgb, 1.0);
}
