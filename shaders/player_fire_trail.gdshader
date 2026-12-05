shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform bool heat_layer = false;
varying vec2 ground_position;
varying float cap;

void vertex() {
	if (heat_layer) {
		VERTEX += (COLOR.gb * 2.0 - 1.0) * (UV.x * 2.0 - 1.0) * 5.0;
	}
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	cap = COLOR.r;
}

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 t = fract(point);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), t.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), t.x),
		t.y
	);
}

vec2 plate_edges(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	float nearest = 8.0;
	float second = 8.0;
	float shade = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 seed = cell + neighbor;
			vec2 jitter = vec2(grain(seed), grain(seed + vec2(13.0, 47.0)));
			vec2 offset = neighbor + 0.16 + jitter * 0.68 - local;
			float distance_squared = dot(offset, offset);
			if (distance_squared < nearest) {
				second = nearest;
				nearest = distance_squared;
				shade = grain(seed + vec2(73.0, 29.0));
			} else {
				second = min(second, distance_squared);
			}
		}
	}
	return vec2(sqrt(second) - sqrt(nearest), shade);
}

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	float age = clamp(UV.y, 0.0, 1.0);
	float heat = 1.0 - smoothstep(0.15, 0.79, age);
	vec2 pixel = floor(ground_position);
	if (heat_layer) {
		float haze = (1.0 - smoothstep(0.25, 1.0, side)) * heat * cap;
		if (haze < 0.015) {
			discard;
		}
		float rise = ground_position.y * 0.80 + TIME * 6.0;
		float ripple = rise + 1.7 * sin(ground_position.x * 0.47 - TIME * 1.6);
		vec2 wave = vec2(sin(ripple), 0.24 * cos(rise));
		vec2 warped = SCREEN_UV + wave * SCREEN_PIXEL_SIZE * (4.2 * haze);
		COLOR = vec4(textureLod(ground_texture, warped, 0.0).rgb, 1.0);
	} else {
		float fleck = grain(pixel);
		float mottle = soft_noise(pixel * 0.29);
		float edge_variation = (fleck - 0.5) * 0.07 + (mottle - 0.5) * 0.20;
		float edge = side + edge_variation * (1.0 - smoothstep(0.63, 1.0, side));
		float footprint = (1.0 - smoothstep(0.22, 0.98, edge)) * cap;
		float visible = 1.0 - smoothstep(0.43, 1.0, age);
		if (footprint * visible < 0.015) {
			discard;
		}
		vec2 plates = plate_edges(pixel / vec2(10.0, 7.5) + vec2(mottle * 0.12, mottle * 0.20));
		float crack = 1.0 - smoothstep(0.028, 0.15, plates.x);
		float ember = crack * smoothstep(0.05, 0.85, plates.y + 0.22 * fleck);
		float rim = 1.0 - smoothstep(0.26, 0.95, edge);
		float flicker = 0.86 + 0.14 * sin(TIME * 5.0 + plates.y * 12.0);
		vec3 charred = mix(vec3(0.34, 0.195, 0.18), vec3(0.52, 0.32, 0.29), 0.62 * plates.y + 0.24 * fleck);
		vec3 hot_color = mix(vec3(0.62, 0.20, 0.18), vec3(1.0, 0.49, 0.37), heat);
		float glow = ember * rim * (0.20 + 0.73 * heat) * flicker;
		float warm_ground = smoothstep(0.31, 0.92, mottle) * rim * heat * 0.17;
		COLOR = vec4(mix(charred, hot_color, min(1.0, glow + warm_ground)), footprint * visible * (0.56 + 0.27 * glow));
	}
}
