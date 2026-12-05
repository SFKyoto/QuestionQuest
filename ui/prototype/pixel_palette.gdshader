// Paleta limitada para a camada de arte pixelada (protótipo).
// Aplicado no SubViewportContainer: cada pixel vira a cor mais próxima da paleta.
// "dither" mistura duas cores vizinhas num padrão 4x4 (Bayer), no tamanho do pixel baixo.
shader_type canvas_item;

uniform bool use_palette = true;
uniform bool dither = false;
uniform float dither_strength = 0.06;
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
	vec4 c = texture(TEXTURE, UV);
	if (use_palette) {
		vec3 col = c.rgb;
		if (dither) {
			ivec2 p = ivec2(UV * vec2(textureSize(TEXTURE, 0))) % 4;
			float t = BAYER[p.y * 4 + p.x] / 16.0 - 0.5;
			col += t * dither_strength;
		}
		c.rgb = nearest(col);
	}
	COLOR = c;
}
