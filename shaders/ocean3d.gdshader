// The sea: layered swell displaced in the vertex stage, fine ripples in the
// normal, foam on crests, around the hull and in the wake. Opaque on purpose
// so eight split-screen views stay cheap. Everything is procedural.
shader_type spatial;
render_mode cull_back;

uniform vec2 offset = vec2(0.0);      // how far the world has scrolled past the ship (m)
uniform float storm = 0.0;
uniform float speed = 0.5;
uniform vec3 deep : source_color = vec3(0.02, 0.16, 0.24);
uniform vec3 shallow : source_color = vec3(0.05, 0.5, 0.5);
uniform vec4 hull = vec4(3.4, 11.5, -9.0, -11.5); // half width, stern z, bow base z, bow tip z
uniform float sink = 0.0;

varying vec2 wq;
varying vec3 vpos;
varying float big;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float w(vec2 q, vec2 d, float wl, float a, float sp, float t) {
	float k = 6.28318 / wl;
	float x = dot(d, q) * k + t * sp * k;
	return a * (sin(x) + 0.22 * sin(2.0 * x + 1.3));
}

float swell(vec2 q, float t) {
	float st = 1.0 + storm * 2.6;
	float h = w(q, vec2(0.287, 0.958), 23.0, 0.15 * st, 2.4, t);
	h += w(q, vec2(-0.6, 0.8), 13.0, 0.085 * st, 1.9, t);
	h += w(q, vec2(0.936, 0.351), 8.5, 0.05 * st, 1.5, t);
	h += w(q, vec2(-0.196, 0.981), 41.0, 0.1 * st * st, 3.0, t);
	return h;
}

float ripples(vec2 q, float t) {
	float h = w(q, vec2(0.8, 0.6), 3.7, 0.028, 1.1, t);
	h += w(q, vec2(-0.71, 0.71), 2.3, 0.018, 0.9, t);
	h += w(q, vec2(0.2, -0.98), 1.4, 0.011, 0.8, t);
	h += w(q, vec2(-0.95, -0.3), 0.9, 0.007, 0.7, t);
	return h * (1.0 + storm);
}

void vertex() {
	vpos = VERTEX;
	wq = VERTEX.xz + offset;
	big = swell(wq, TIME);
	VERTEX.y += big;
}

void fragment() {
	float t = TIME;
	float dist = length(vpos.xz);
	float fine = 1.0 - smoothstep(25.0, 110.0, dist);
	float e = 0.3;
	float h0 = swell(wq, t) + ripples(wq, t) * fine;
	float hx = swell(wq + vec2(e, 0.0), t) + ripples(wq + vec2(e, 0.0), t) * fine;
	float hz = swell(wq + vec2(0.0, e), t) + ripples(wq + vec2(0.0, e), t) * fine;
	vec3 n = normalize(vec3(-(hx - h0) / e, 1.0, -(hz - h0) / e));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float st = 1.0 + storm * 2.6;
	float crest = clamp(big / (0.3 * st) * 0.5 + 0.5, 0.0, 1.0);
	float nz = vnoise(wq * 0.9 + vec2(0.0, t * 0.25)) * 0.6 + vnoise(wq * 2.7 - vec2(t * 0.2, 0.0)) * 0.4;
	float foam = smoothstep(0.8 - storm * 0.05, 1.0, crest * 0.62 + nz * 0.5) * fine;

	// Foam hugging the hull, the bow wave and the wake.
	float hw = hull.x;
	float taper = clamp((vpos.z - hull.w) / (hull.z - hull.w), 0.0, 1.0);
	float d = max(abs(vpos.x) - hw * taper, max(hull.w - vpos.z, vpos.z - hull.y));
	float churn = vnoise(vec2(vpos.x * 2.2, vpos.z * 1.1 - t * (1.0 + speed * 3.0))) ;
	float ring = (1.0 - smoothstep(0.0, 1.1 + speed * 0.8, d)) * step(0.0, d + 0.4);
	foam = max(foam, smoothstep(0.35, 0.75, ring * (0.55 + churn * 0.75)));
	float behind = vpos.z - hull.y;
	if (behind > 0.0) {
		float width = hw * 0.8 + behind * 0.32;
		float lane = 1.0 - smoothstep(width * 0.6, width, abs(vpos.x));
		float fade = 1.0 - smoothstep(0.0, 34.0, behind);
		foam = max(foam, smoothstep(0.5, 0.9, lane * fade * (0.35 + speed * 0.5) + churn * 0.45 * lane * fade));
	}
	foam *= 1.0 - sink;

	vec3 col = mix(deep, shallow, crest * crest * 0.75);
	col = mix(col, vec3(0.93, 0.97, 1.0) * (1.0 - storm * 0.35), foam);
	ALBEDO = col;
	ROUGHNESS = mix(0.07, 0.55, foam);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	// A little light scattering through thin crests keeps the water lively.
	EMISSION = shallow * crest * crest * 0.16 * (1.0 - foam) * (1.0 - storm * 0.7);
}
