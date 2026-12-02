shader_type canvas_item;

// Sombra projetada (crepúsculo do mapa 1): cópia preta do sprite, achatada e
// inclinada pelo ProjectedShadow. Forte na base (pé do objeto) e some na ponta;
// dentro da luz dos postes acesos quase desaparece.

uniform vec2 lights[16];
uniform int light_count = 0;
uniform float inner = 16.0;
uniform float outer = 52.0;
uniform float strength = 1.0;
uniform vec2 base_pos;
uniform float max_len = 60.0;
uniform float tip_alpha = 0.4;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float lit = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= light_count) {
			break;
		}
		lit = max(lit, 1.0 - smoothstep(inner, outer, distance(world_pos, lights[i])));
	}
	c.a *= 1.0 - strength * lit;
	float t = clamp(distance(world_pos, base_pos) / max_len, 0.0, 1.0);
	c.a *= mix(1.0, tip_alpha, smoothstep(0.4, 1.05, t));
	COLOR = c;
}
