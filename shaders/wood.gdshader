// Procedural deck planking: per-plank tone, grain, growth rings, seams,
// butt joints, nails, rail ambient occlusion and wetness.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform float plank_h = 26.0;
uniform vec3 tone = vec3(0.56, 0.39, 0.23);
uniform float rim = 0.0;
uniform float wet = 0.0;
uniform float frost = 0.0;
uniform float cy = 380.0;
uniform float half_h = 130.0;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 p = lp;
	if (rim > 0.5) {
		// Hull rail: dark weathered wood running around the ship.
		float g = sh_fbm(vec2(p.x * 0.05, p.y * 0.05)) ;
		vec3 c = tone * 0.5 * (0.75 + 0.5 * g);
		c *= 0.85 + 0.25 * (1.0 - (p.y - 230.0) / 300.0);
		c = mix(c, vec3(0.86, 0.91, 0.95), frost * 0.5 * smoothstep(0.4, 0.7, g));
		COLOR = vec4(c, 1.0);
	} else {
		float row = floor(p.y / plank_h);
		float fy = fract(p.y / plank_h);
		float rh = sh_hash(vec2(row, 7.1));
		float seg_len = 170.0 + rh * 140.0;
		float px = p.x + rh * 400.0;
		float seg = floor(px / seg_len);
		float fx = fract(px / seg_len);
		float sv = sh_hash(vec2(row, seg));
		float g = sh_fbm(vec2(p.x * 0.010 + sv * 50.0, p.y * 0.30 + row * 3.0));
		float rings = sin(p.y * 0.9 + g * 30.0 + sv * 40.0) * 0.5 + 0.5;
		vec3 c = tone * (0.78 + 0.36 * sv);
		c *= 0.84 + 0.28 * g;
		c = mix(c, c * 0.76, smoothstep(0.55, 1.0, rings) * 0.55);
		// Fine grain streaks.
		c *= 0.94 + 0.12 * sh_noise(vec2(p.x * 0.04, p.y * 2.2));
		float seam = smoothstep(0.0, 0.08, fy) * smoothstep(1.0, 0.92, fy);
		float joint = smoothstep(0.0, 0.01, fx) * smoothstep(1.0, 0.99, fx);
		c *= mix(0.3, 1.0, seam * joint);
		float lx = fx * seg_len;
		float nail = smoothstep(2.4, 1.2, length(vec2(lx - 7.0, (fy - 0.5) * plank_h)));
		c = mix(c, vec3(0.16, 0.15, 0.15), nail * 0.85);
		float edge = smoothstep(half_h - 2.0, half_h - 46.0, abs(p.y - cy));
		c *= mix(0.55, 1.0, edge);
		c *= 0.9 + 0.14 * (1.0 - (p.y - 250.0) / 260.0);
		// Wet planks darken and pick up a cold sheen.
		float puddle = smoothstep(0.45, 0.75, sh_fbm(p * 0.01 + 3.0));
		float w = clamp(wet * 1.4 + puddle * wet, 0.0, 1.0);
		c *= 1.0 - w * 0.38;
		c += vec3(0.05, 0.08, 0.1) * w * smoothstep(0.6, 0.9, sh_fbm(p * 0.03 + TIME * 0.2));
		// Frost: rime in the seams and along the rails, glassy ice patches.
		float rime = frost * (1.0 - seam * joint * 0.7) * 0.55 + frost * (1.0 - edge) * 0.5;
		float glaze = frost * smoothstep(0.55, 0.7, sh_fbm(p * 0.012 + 9.0));
		c = mix(c, vec3(0.84, 0.9, 0.95), clamp(rime, 0.0, 0.8));
		c = mix(c, vec3(0.62, 0.78, 0.88), glaze * 0.55);
		c += vec3(0.9, 0.95, 1.0) * glaze * 0.25 * smoothstep(0.75, 0.95, sh_noise(p * 0.08));
		COLOR = vec4(c, 1.0);
	}
}
