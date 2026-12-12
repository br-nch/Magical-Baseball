shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Whole field surface in one shader: mowing stripes, infield dirt, base
// cut-outs, warning track, foul lines and batter's boxes.
// World space: home at origin, outfield toward -Z, first base on +X.

uniform vec3 grass_a : source_color = vec3(0.32, 0.60, 0.22);
uniform vec3 grass_b : source_color = vec3(0.28, 0.555, 0.195);
uniform vec3 dirt_col : source_color = vec3(0.72, 0.49, 0.31);
uniform vec3 chalk_col : source_color = vec3(0.97, 0.97, 0.93);
uniform float base_dist = 20.0;
uniform float mound_dist = 13.5;
uniform float fence_line = 48.0;
uniform float fence_center = 58.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float box_edge(vec2 p, vec2 c, vec2 half_size, float w) {
	vec2 d = abs(p - c) - half_size;
	float o = max(d.x, d.y);
	return step(abs(o), w);
}

void fragment() {
	vec2 p = world_pos.xz;
	float u = dot(p, vec2(0.70710678, -0.70710678));   // along home -> 1B
	float v = dot(p, vec2(-0.70710678, -0.70710678));  // along home -> 3B
	float d = length(p);
	float ang = atan(p.x, -p.y);
	float fence_r = fence_line + (fence_center - fence_line) * cos(2.0 * clamp(ang, -0.785398, 0.785398));

	float c1 = step(0.5, fract(u / 6.0));
	float c2 = step(0.5, fract(v / 6.0));
	vec3 grass = mix(grass_a, grass_b, abs(c1 - c2));
	vec3 col = grass;

	float dm = length(p - vec2(0.0, -mound_dist));
	if (dm < 21.0 && u > -2.5 && v > -2.5) col = dirt_col;
	if (u > 1.1 && v > 1.1 && u < base_dist - 1.2 && v < base_dist - 1.2) col = grass;
	if (dm < 2.4) col = dirt_col;
	if (d < 3.2) col = dirt_col;
	if (length(vec2(u - base_dist, v)) < 1.8 || length(vec2(u, v - base_dist)) < 1.8 || length(vec2(u - base_dist, v - base_dist)) < 1.8) col = dirt_col;

	if (d > fence_r - 3.5 && d < fence_r + 2.0 && -p.y > 0.0) col = dirt_col * 0.9;

	float lw = 0.06;
	bool on_line = (abs(v) < lw && u > 0.0) || (abs(u) < lw && v > 0.0);
	if (on_line && d < fence_r) col = chalk_col;
	if (box_edge(p, vec2(-1.0, 0.0), vec2(0.55, 0.85), 0.035) > 0.5 || box_edge(p, vec2(1.0, 0.0), vec2(0.55, 0.85), 0.035) > 0.5) col = chalk_col;

	float n = fract(sin(dot(floor(p * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	col *= 0.95 + 0.07 * n;
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
