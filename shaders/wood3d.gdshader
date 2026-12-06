// Planked, weathered wood for the deck and hull. Works in model space so the
// grain stays put while the ship rolls. Supports painted bands, a wet sheen
// (flooding, storms) and frost (Frozen North).
shader_type spatial;

uniform vec3 base : source_color = vec3(0.56, 0.37, 0.2);
uniform float mode = 0.0;          // 0: deck (planks side by side), 1: hull (strakes stacked)
uniform float plank = 0.26;
uniform vec3 paint : source_color = vec3(0.07, 0.33, 0.38);
uniform float paint_lo = 100.0;
uniform float paint_hi = 100.0;
uniform vec3 trim : source_color = vec3(0.82, 0.6, 0.2);
uniform float trim_y = 100.0;
uniform float waterline = -100.0;
uniform float wet = 0.0;
uniform float frost = 0.0;

varying vec3 lp;
varying vec3 ln;

float hash1(float p) {
	return fract(sin(p * 91.345) * 47453.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	float across = mix(lp.x, lp.y, mode);
	float along = lp.z;
	float id = floor(across / plank);
	float fr = fract(across / plank);
	float seam = smoothstep(0.0, 0.05, fr) * smoothstep(1.0, 0.95, fr);
	float len = 2.8;
	float off = hash1(id) * len;
	float j = fract((along + off) / len);
	float butt = smoothstep(0.0, 0.01, j) * smoothstep(1.0, 0.99, j);
	float tone = hash2(vec2(id, floor((along + off) / len)));
	float grain = vnoise(vec2(across * 46.0, along * 2.6)) * 0.55 + vnoise(vec2(across * 120.0, along * 8.0)) * 0.45;
	vec3 col = base * (0.8 + 0.3 * tone) * (0.84 + 0.3 * grain);
	// Nail heads either side of every butt joint.
	float nail = smoothstep(0.035, 0.02, length(vec2((fr - 0.5) * plank, (min(j, 1.0 - j)) * len - 0.07)));
	col = mix(col, vec3(0.12, 0.1, 0.09), nail * 0.8);

	float rough = 0.8;
	float wear = vnoise(lp.zy * 3.1 + lp.xx) * 0.6 + vnoise(lp.zy * 11.0) * 0.4;
	float in_paint = step(paint_lo, lp.y) * step(lp.y, paint_hi);
	float chipped = smoothstep(0.2, 0.34, wear);
	col = mix(col, paint * (0.85 + 0.25 * tone), in_paint * chipped);
	rough = mix(rough, 0.5, in_paint * chipped);
	float in_trim = step(trim_y, lp.y);
	col = mix(col, trim * (0.9 + 0.2 * grain), in_trim);
	rough = mix(rough, 0.42, in_trim);
	// Tar and weed below the waterline.
	float under = 1.0 - smoothstep(waterline - 0.1, waterline + 0.5 + wear * 0.4, lp.y);
	col = mix(col, vec3(0.07, 0.1, 0.08), under * 0.8);

	col *= mix(0.3, 1.0, seam * butt);
	float w = clamp(wet, 0.0, 1.0);
	col *= mix(1.0, 0.6, w);
	rough = mix(rough, 0.36, w);
	float up = clamp(ln.y, 0.0, 1.0);
	float fz = frost * smoothstep(0.45, 0.8, vnoise(lp.xz * 1.6) * 0.55 + vnoise(lp.xz * 6.0) * 0.2 + up * 0.5);
	col = mix(col, vec3(0.84, 0.92, 0.98), fz * 0.82);
	rough = mix(rough, 0.16, fz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
}
