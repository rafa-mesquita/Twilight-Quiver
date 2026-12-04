shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float age = 0.0;

void fragment() {
	vec2 field = UV * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(0.40, 1.0, length(field));
	if (edge <= 0.0) {
		discard;
	}
	float rise = field.y * 13.0 + age * 5.0;
	float crosswind = sin(field.x * 9.0 + age * 1.4);
	vec2 wave = vec2(
		sin(rise + 1.6 * crosswind) + 0.28 * sin(rise * 1.8 - field.x * 12.0),
		0.23 * cos(rise * 0.8 + field.x * 11.0)
	);
	float heat = smoothstep(0.0, 0.25, age) * edge * COLOR.a;
	vec2 sample_uv = SCREEN_UV + wave * SCREEN_PIXEL_SIZE * (3.6 * heat);
	COLOR = vec4(textureLod(ground_texture, sample_uv, 0.0).rgb, 1.0);
}
