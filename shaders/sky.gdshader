// Painted sky: a soft gradient, a warm sun and puffy cartoon clouds with real
// shading. No time input, so the reflection map only refreshes when the
// weather actually changes.
shader_type sky;

uniform vec3 top : source_color = vec3(0.16, 0.38, 0.72);
uniform vec3 horizon : source_color = vec3(0.8, 0.84, 0.86);
uniform vec3 sea : source_color = vec3(0.1, 0.25, 0.32);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_dark : source_color = vec3(0.55, 0.6, 0.7);
uniform float cover = 0.45;
uniform vec2 drift = vec2(0.0);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon, top, pow(h, 0.55));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sunc = LIGHT0_COLOR * LIGHT0_ENERGY;
	col += sunc * (pow(s, 900.0) * 6.0 + pow(s, 24.0) * 0.22 + pow(s, 4.0) * 0.06);
	if (d.y > 0.01) {
		vec2 uv = d.xz / (d.y + 0.22) * 0.9 + drift;
		float n = fbm(uv);
		float lo = 1.0 - cover;
		float c = smoothstep(lo * 0.72, lo * 0.72 + 0.1, n);
		float thick = smoothstep(lo * 0.72, lo * 0.72 + 0.4, n);
		float lit = fbm(uv + LIGHT0_DIRECTION.xz * 0.12);
		vec3 cc = mix(cloud_lit, cloud_dark, clamp(thick * 0.9 + (n - lit) * 3.0, 0.0, 1.0));
		cc += sunc * pow(s, 6.0) * 0.12 * (1.0 - thick);
		col = mix(col, cc, c * smoothstep(0.01, 0.16, d.y));
	}
	if (d.y < 0.0) {
		col = mix(horizon, sea, smoothstep(0.0, -0.08, d.y));
	}
	COLOR = col;
}
