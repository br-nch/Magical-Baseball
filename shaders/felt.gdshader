shader_type canvas_item;
// Woolly speckle over everything a menu draws, so flat shapes read as felt.

uniform float strength = 0.16;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy);
	float fine = hash(px);
	float clump = hash(floor(px * vec2(0.5, 0.34)) + 57.0);
	COLOR.rgb *= 1.0 - strength * (0.6 * fine + 0.4 * clump);
}
