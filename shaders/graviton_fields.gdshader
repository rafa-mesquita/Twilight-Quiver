shader_type canvas_item;
render_mode unshaded;

uniform sampler2D field_mask : hint_screen_texture, repeat_disable, filter_nearest;

const vec3 FIELD_TINT = vec3(0.76, 0.77, 0.86);
const float MAX_FIELD_OPACITY = 0.28;
const float MAX_FILL_OPACITY = 0.13;
const float MAX_WAVE_OPACITY = 0.08;

void fragment() {
	// A máscara aditiva usa RGB para preenchimento, contorno e ondas.
	// Limites separados mantêm o contorno legível mesmo com muitos campos.
	vec3 coverage = textureLod(field_mask, SCREEN_UV, 0.0).rgb;
	float opacity = min(coverage.r, MAX_FILL_OPACITY) + coverage.g + min(coverage.b, MAX_WAVE_OPACITY);
	COLOR = vec4(FIELD_TINT, min(opacity, MAX_FIELD_OPACITY));
}
