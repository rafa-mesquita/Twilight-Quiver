shader_type canvas_item;

uniform vec2 axes = vec2(57.0, 31.35);
uniform vec2 flame_anchors[9];
uniform float age = 0.0;
uniform bool hostile = false;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), f.x),
		f.y
	);
}

// A diferença entre as duas distâncias revela a emenda entre placas vizinhas.
vec2 plate_edges(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float nearest = 8.0;
	float next_nearest = 8.0;
	float shade = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 seed = cell + neighbor;
			vec2 jitter = vec2(grain(seed), grain(seed + vec2(13.0, 47.0)));
			vec2 delta = neighbor + 0.14 + jitter * 0.72 - local;
			float d = dot(delta, delta);
			if (d < nearest) {
				next_nearest = nearest;
				nearest = d;
				shade = grain(seed + vec2(73.0, 29.0));
			} else {
				next_nearest = min(next_nearest, d);
			}
		}
	}
	return vec2(sqrt(next_nearest) - sqrt(nearest), shade);
}

void fragment() {
	// Os detalhes seguem a grade de pixels do cenário em qualquer zoom.
	vec2 pixel = floor((UV * 2.0 - 1.0) * axes * 1.12) + 0.5;
	vec2 field = pixel / axes;
	float mottle = soft_noise(pixel * vec2(0.14, 0.22));
	float broad_patch = soft_noise(pixel * vec2(0.078, 0.12) + 11.0);
	float grit = soft_noise(pixel * 0.46 + 19.0);
	float border = length(field) + 0.18 * (mottle - 0.47);
	float footprint = (1.0 - smoothstep(0.90, 1.04, border)) * smoothstep(0.0, 0.26, age);
	if (footprint <= 0.0) {
		discard;
	}

	float flame_heat = 0.0;
	for (int i = 0; i < 9; i++) {
		float distance_to_flame = length((flame_anchors[i] - field) * vec2(1.0, 0.85));
		flame_heat = max(flame_heat, 1.0 - smoothstep(0.02, 0.30, distance_to_flame));
	}
	vec2 warp = vec2(soft_noise(pixel * 0.17 + 3.0), soft_noise(pixel * 0.19 - 5.0)) - 0.5;
	vec2 plates = plate_edges(pixel / vec2(23.0, 14.0) + warp * 0.32);
	float ash = smoothstep(0.28, 0.84, 0.48 * mottle + 0.28 * broad_patch + 0.24 * plates.y);
	float seam = 1.0 - smoothstep(0.045, 0.19, plates.x);
	float ignition = smoothstep(0.23, 0.72, broad_patch * 0.77 + flame_heat * 0.50);
	float pulse = 0.82 + 0.18 * sin(age * 4.6 + broad_patch * 8.0);
	float glow = seam * ignition * pulse;
	float ember = (1.0 - smoothstep(0.016, 0.065, plates.x)) * ignition * pulse;

	float charred_rim = (1.0 - smoothstep(0.018, 0.11, abs(border - 0.94)))
		* smoothstep(0.34, 0.72, 0.71 * mottle + 0.29 * grit);
	float ash_grain = smoothstep(0.61, 0.80, grit);
	vec3 char_color = hostile ? vec3(0.26, 0.09, 0.12) : vec3(0.24, 0.112, 0.087);
	vec3 soil_color = hostile ? vec3(0.76, 0.21, 0.22) : vec3(0.80, 0.33, 0.155);
	vec3 glow_color = hostile ? vec3(0.98, 0.27, 0.32) : vec3(0.99, 0.40, 0.14);
	vec3 ember_color = hostile ? vec3(1.0, 0.62, 0.62) : vec3(1.0, 0.70, 0.33);
	float char_strength = min(0.92, 0.64 * ash + 0.22 * seam + 0.42 * charred_rim + 0.12 * ash_grain);
	vec3 dirt = mix(soil_color, char_color, char_strength);
	dirt = mix(dirt, glow_color, flame_heat * 0.40 + glow * 0.50);
	dirt = mix(dirt, ember_color, ember * 0.88);
	float opacity = 0.24 + 0.09 * ash + 0.17 * flame_heat + 0.11 * seam + 0.39 * ember + 0.12 * charred_rim;
	COLOR = vec4(dirt, COLOR.a * footprint * min(opacity, 0.84));
}
