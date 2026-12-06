// A patched canvas sail that bellies with the wind and flutters when it luffs.
shader_type spatial;
render_mode cull_disabled;

uniform float belly = 0.6;
uniform float luff = 0.0;
uniform vec2 size = vec2(5.6, 5.0);
uniform float gloom = 0.0;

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
	float u = UV.x;
	float v = UV.y;
	float sx = sin(u * PI);
	float sy = sin(v * 2.6 + 0.25);
	float flut = sin(TIME * (5.0 + luff * 7.0) + u * 11.0 + v * 6.0) * (0.03 + 0.16 * luff);
	float b = belly + flut;
	VERTEX.z += b * sx * sy;
	float dx = b * cos(u * PI) * PI / size.x * sy;
	float dy = -b * sx * cos(v * 2.6 + 0.25) * 2.6 / size.y;
	NORMAL = normalize(vec3(-dx, -dy, 1.0));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 uv = UV;
	vec3 col = vec3(0.93, 0.88, 0.76);
	// Broad faded stripes, stitched seams and reef bands.
	float stripe = step(0.5, fract(uv.x * 3.0));
	col = mix(col, vec3(0.74, 0.25, 0.2), stripe * 0.82);
	float seam = smoothstep(0.012, 0.0, abs(fract(uv.x * 6.0) - 0.5) - 0.488);
	col *= 1.0 - seam * 0.3;
	float reef = smoothstep(0.012, 0.004, abs(uv.y - 0.33)) + smoothstep(0.012, 0.004, abs(uv.y - 0.62));
	col *= 1.0 - reef * 0.22;
	// A few honest patches: this ship has seen things.
	for (int i = 0; i < 3; i++) {
		vec2 c = vec2(0.22 + float(i) * 0.29, 0.3 + hash2(vec2(float(i), 3.0)) * 0.45);
		vec2 q = abs(uv - c) - vec2(0.055, 0.07);
		float inside = step(max(q.x, q.y), 0.0);
		float edge = inside * step(-0.008, max(q.x, q.y));
		col = mix(col, vec3(0.62, 0.6, 0.5) + vec3(0.1, 0.02, -0.05) * float(i), inside * 0.85);
		col *= 1.0 - edge * 0.45;
	}
	col *= 0.86 + 0.2 * vnoise(uv * vec2(60.0, 90.0)) ;
	col *= 0.9 + 0.14 * vnoise(uv * 5.0);
	ALBEDO = col * (1.0 - gloom * 0.25);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	// Sunlight glowing through the canvas.
	EMISSION = col * (0.34 - gloom * 0.26);
}
