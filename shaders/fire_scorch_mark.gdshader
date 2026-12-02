shader_type canvas_item;

// Marca da flecha de fogo cravada: brasa que esfria até virar queimado. Pinta só
// os pixels do sprite com a mesma máscara radial do gelo (coordenadas de MUNDO).
// `heat` cai de 1 → 0: a borda apaga primeiro, o centro por último.

uniform vec2 impact = vec2(0.0);
uniform float radius = 14.0;
uniform float heat = 1.0;
uniform vec4 ember_core : source_color = vec4(1.0, 0.86, 0.42, 1.0);
uniform vec4 ember_mid : source_color = vec4(1.0, 0.47, 0.13, 1.0);
uniform vec4 ember_edge : source_color = vec4(0.72, 0.16, 0.09, 1.0);
uniform vec4 char_core : source_color = vec4(0.11, 0.07, 0.06, 1.0);
uniform vec4 char_edge : source_color = vec4(0.29, 0.17, 0.11, 1.0);
uniform float strength = 0.9;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 wp = floor(world_pos);
	float d = distance(wp, floor(impact));
	float t = clamp(1.0 - d / radius, 0.0, 1.0);
	// Borda irregular: ruído só na parte de fora.
	float n = (hash(wp) - 0.5) * 0.45 * (1.0 - t);
	float m = clamp(t + n, 0.0, 1.0);
	// Curva mais aberta que a do gelo: a brasa precisa aparecer na beirada do objeto.
	m = pow(m, 1.25);
	// Degraus de pixel art.
	m = floor(m * 5.0) / 5.0;
	// Calor local: o centro segura a brasa mais tempo que a borda.
	float h = clamp(heat * 1.5 - (1.0 - m) * 0.9, 0.0, 1.0);
	h = floor(h * 4.0) / 4.0;
	vec3 ember = mix(ember_edge.rgb, ember_mid.rgb, smoothstep(0.15, 0.5, m));
	ember = mix(ember, ember_core.rgb, smoothstep(0.6, 0.95, m));
	vec3 charc = mix(char_edge.rgb, char_core.rgb, smoothstep(0.3, 0.8, m));
	vec3 col = mix(charc, ember, h);
	// COLOR já vem com a textura × modulate: usa o alfa dele.
	// Brasa quente é mais opaca que o queimado frio.
	float a = mix(min(m * 1.3, 1.0) * strength, min(m * 1.7, 1.0), h);
	COLOR = vec4(col, COLOR.a * a);
}
