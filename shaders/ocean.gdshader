// Semi-realistic top-down ocean: fbm swell, lit normals, sun glints, crest foam,
// hull foam, bow wave, wake and the ship's shadow. Pure math, no textures.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform vec2 rect_origin = vec2(-40.0, -40.0);
uniform vec2 rect_size = vec2(1360.0, 800.0);
uniform float scroll = 0.0;
uniform float ship_y = 0.0;
uniform float storm = 0.0;
uniform float speed = 0.5;
uniform vec4 hull = vec4(80.0, 250.0, 900.0, 510.0); // stern x, top y, bow-base x, bottom y
uniform float bow_tip = 1000.0;
uniform float hull_offset_y = 0.0;
uniform float ice = 0.0;

float waves(vec2 p, float t) {
	float h = sh_fbm(p * 0.0055 + vec2(t * 0.04, t * 0.025));
	h += 0.45 * sh_fbm(p * 0.016 - vec2(t * 0.07, -t * 0.04));
	return h;
}

float hull_sdf(vec2 s) {
	float cy = (hull.y + hull.w) * 0.5;
	float hh = (hull.w - hull.y) * 0.5;
	vec2 c = vec2((hull.x + hull.z) * 0.5, cy);
	vec2 b = vec2((hull.z - hull.x) * 0.5, hh);
	vec2 d = abs(s - c) - b;
	float box = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	float bow = 1e5;
	if (s.x > hull.z) {
		vec2 a = vec2(hull.z, hull.y);
		vec2 tip = vec2(bow_tip, cy);
		vec2 q = vec2(s.x, cy - abs(s.y - cy));
		vec2 e = tip - a;
		vec2 w = q - a;
		float h = clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		float dist = length(w - e * h);
		float side = e.x * w.y - e.y * w.x;
		bow = side > 0.0 ? -dist : dist;
		bow = max(bow, hull.z - s.x);
	}
	return min(box, bow);
}

void fragment() {
	vec2 s = UV * rect_size + rect_origin;
	vec2 hs = s - vec2(0.0, hull_offset_y);
	float t = TIME;
	vec2 p = vec2(s.x + scroll, s.y + ship_y);
	float h = waves(p, t);
	float hx = waves(p + vec2(2.0, 0.0), t) - h;
	float hy = waves(p + vec2(0.0, 2.0), t) - h;
	float rough = 18.0 + storm * 26.0;
	vec3 n = normalize(vec3(-hx * rough, -hy * rough, 1.0));
	vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
	float diff = clamp(dot(n, L), 0.0, 1.0);

	vec3 deep = mix(vec3(0.015, 0.11, 0.19), vec3(0.02, 0.06, 0.10), storm);
	vec3 shallow = mix(vec3(0.05, 0.27, 0.36), vec3(0.10, 0.18, 0.23), storm);
	deep = mix(deep, vec3(0.04, 0.13, 0.19), ice);
	shallow = mix(shallow, vec3(0.20, 0.40, 0.48), ice);
	vec3 col = mix(deep, shallow, smoothstep(0.35, 1.1, h));
	col *= 0.72 + 0.48 * diff;
	vec3 R = reflect(-L, n);
	float spec = pow(clamp(R.z, 0.0, 1.0), 140.0);
	col += vec3(1.0, 0.94, 0.82) * spec * 0.55 * (1.0 - storm * 0.8);
	// Sky reflection gradient (fresnel-ish on slopes).
	col += vec3(0.20, 0.28, 0.34) * (1.0 - n.z) * 0.9;

	// Wave-crest foam, more of it in a storm.
	float crest = smoothstep(1.12 - storm * 0.14, 1.32, h + 0.2 * sh_fbm(p * 0.05 + t * 0.2));
	col = mix(col, vec3(0.82, 0.88, 0.9), crest * (0.25 + storm * 0.45));

	// Frozen North: drifting slush and pancake ice.
	if (ice > 0.0) {
		float pan = sh_fbm(p * 0.018 + vec2(3.7, 1.2));
		float slush = smoothstep(0.64, 0.69, pan);
		float rim = smoothstep(0.62, 0.645, pan) - slush;
		vec3 icec = vec3(0.82, 0.9, 0.95) * (0.85 + 0.25 * sh_noise(p * 0.15)) * (0.8 + 0.35 * diff);
		col = mix(col, icec, slush * ice * 0.9);
		col += vec3(0.6, 0.75, 0.8) * rim * ice * 0.5;
	}

	// Foam hugging the hull, bow wave and wake.
	float d = hull_sdf(hs);
	float fn = sh_fbm(p * 0.06 + vec2(t * 0.6, 0.0));
	float foam = smoothstep(26.0, 2.0, d) * smoothstep(0.3, 0.65, fn);
	float cy = (hull.y + hull.w) * 0.5;
	float bowf = smoothstep(90.0, 0.0, length(hs - vec2(bow_tip, cy))) * (0.4 + speed) * fn;
	float behind = hull.x - hs.x;
	float spread = (hull.w - hull.y) * 0.32 + behind * 0.25;
	float wake = step(0.0, behind) * smoothstep(spread, spread * 0.55, abs(hs.y - cy))
			* exp(-behind * 0.007) * smoothstep(0.3, 0.7, sh_fbm(p * 0.05 + vec2(t * 0.3, 0.0)));
	foam = clamp(foam + bowf + wake * (0.3 + speed * 0.7), 0.0, 1.0);
	col = mix(col, vec3(0.93, 0.96, 0.98), foam * 0.85);

	// The ship's soft shadow on the water (sun from the top-left).
	float shd = hull_sdf(hs - vec2(16.0, 22.0));
	col *= 1.0 - 0.38 * smoothstep(24.0, -14.0, shd);

	COLOR = vec4(col, 1.0);
}
