shader_type canvas_item;

// Mancha de gelo da flecha de gelo cravada: pinta só os pixels do sprite (alfa da
// textura) com uma máscara radial em coordenadas de MUNDO, forte no ponto de
// impacto e sumindo pra fora. Ruído por pixel deixa a borda "cristalizada".

uniform vec2 impact = vec2(0.0);
uniform float radius = 14.0;
uniform vec4 frost_color : source_color = vec4(0.62, 0.88, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.9, 0.98, 1.0, 1.0);
uniform float strength = 0.92;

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
	// Borda cristalizada: ruído só na parte de fora.
	float n = (hash(wp) - 0.5) * 0.45 * (1.0 - t);
	float m = clamp(t + n, 0.0, 1.0);
	m = m * m;
	// Quantiza em degraus (pixel art, sem degradê liso).
	m = floor(m * 5.0) / 5.0;
	vec3 col = mix(frost_color.rgb, core_color.rgb, smoothstep(0.55, 0.9, m));
	// COLOR já vem com a textura × modulate: usa o alfa dele (sem contar a textura 2x).
	COLOR = vec4(col, COLOR.a * m * strength);
}
