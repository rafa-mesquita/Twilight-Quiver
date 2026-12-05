shader_type canvas_item;
render_mode unshaded;

uniform float halo_strength : hint_range(0.0, 1.0) = 1.0;

float sparkle(vec2 pixel, vec2 anchor, float phase) {
	float rise = 3.0 * fract(phase);
	vec2 offset = abs(pixel - (anchor - vec2(0.0, floor(rise))));
	float core = 1.0 - step(1.0, offset.x + offset.y);
	float arms = 1.0 - step(2.0, offset.x + offset.y);
	float pulse = sin(PI * fract(phase));
	return (0.47 * core + 0.13 * arms) * pulse * pulse;
}

float light_falloff(vec2 pixel, vec2 center, vec2 spread) {
	vec2 delta = (pixel - center) / spread;
	return exp(-dot(delta, delta));
}

void fragment() {
	vec2 position = UV * vec2(56.0, 48.0);
	float mantle = light_falloff(position, vec2(28.0, 25.0), vec2(10.0, 11.0));
	float crown = light_falloff(position, vec2(28.0, 14.0), vec2(7.0, 9.0));
	float glow = (0.58 * mantle + 0.16 * crown) * (0.88 + 0.12 * sin(TIME * 1.8)) * halo_strength;
	vec2 pixel = floor(position);
	float sparks = max(sparkle(pixel, vec2(17.0, 26.0), TIME * 0.53),
		sparkle(pixel, vec2(39.0, 29.0), TIME * 0.48 + 0.5));
	sparks = max(sparks, sparkle(pixel, vec2(35.0, 12.0), TIME * 0.42 + 0.7));
	float preview_spark = sparkle(pixel, vec2(20.0, 35.0), TIME * 0.56 + 0.3);
	sparks = max(sparks, preview_spark * (1.0 - halo_strength));
	vec3 gold = mix(vec3(1.0, 0.71, 0.29), vec3(1.0, 0.94, 0.70), clamp(glow + sparks, 0.0, 1.0));
	COLOR = vec4(gold, max(glow, sparks));
}
