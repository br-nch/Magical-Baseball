shader_type canvas_item;
// Broken-TV picture for the Entity's jumpscare: static over the film of him,
// torn sideways in bands, with scanlines. See scripts/abilities/jumpscare_cut.gd.

uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform float clock = 0.0;   // seconds since the cut
uniform float snow = 1.0;    // 1 = nothing but static
uniform float tear = 0.3;    // how badly the picture is torn sideways
uniform float dark = 0.0;    // 1 = the picture has died: black but for a trace of grain
uniform float clear = 0.0;   // 1 = the static has broken up completely

const float LINES = 240.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float tick = floor(clock * 30.0);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 cell = floor(UV * vec2(LINES * aspect, LINES));

	// bands of lines slip sideways, a few of them a long way
	float band = floor(UV.y * 26.0 + tick * 3.0);
	float slip = (hash(vec2(band, tick)) - 0.5) * step(0.72, hash(vec2(band, tick + 9.0)));
	float wobble = sin(UV.y * 40.0 + clock * 30.0) * 0.002;
	vec2 uv = vec2(UV.x + slip * 0.12 * tear + wobble, UV.y);
	float split = 0.005 + 0.003 * tear;
	vec3 film = vec3(texture(picture, uv + vec2(split, 0.0)).r, texture(picture, uv).g, texture(picture, uv - vec2(split, 0.0)).b);

	// grain in short horizontal dashes, like a dead channel
	float grain = hash(vec2(floor(cell.x * 0.5) + tick * 37.0, cell.y + tick * 17.0));
	grain = mix(grain, hash(cell + tick * 53.0), 0.5);
	grain = smoothstep(0.15, 0.95, grain);
	// a dark bar rolls down the screen
	float roll = fract(UV.y - clock * 0.9);
	grain *= 0.72 + 0.28 * smoothstep(0.0, 0.12, roll) * smoothstep(1.0, 0.7, roll);
	vec3 noise = grain * vec3(0.80, 0.86, 0.90);

	vec3 col = mix(film, noise, snow);
	col *= 0.86 + 0.14 * sin(UV.y * LINES * 6.28318);
	col = mix(col, vec3(0.03) * grain, dark);
	vec2 c = UV - 0.5;
	col *= 1.0 - dot(c, c) * 0.9;

	// clearing: whole bands drop out first, then the last specks
	float hold = hash(vec2(floor(UV.y * 48.0), 3.0)) * 0.6 + hash(cell + tick) * 0.4;
	COLOR = vec4(col, step(clear, hold) * step(clear, 0.999));
}
