// Screen-space grade: soft bloom, filmic tone, teal/orange split, storm
// desaturation, lightning, low-water danger pulse, vignette and grain.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float storm = 0.0;
uniform float flash = 0.0;
uniform float danger = 0.0;
uniform float cold = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, uv).rgb;
	vec3 blur = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		blur += texture(screen_tex, uv + vec2(cos(a), sin(a)) * px * 6.0).rgb;
	}
	blur /= 8.0;
	c += max(blur - 0.82, 0.0) * 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, c * vec3(0.9, 1.0, 1.07), 1.0 - l);
	c = mix(c, c * vec3(1.07, 1.02, 0.93), l);
	c = (c - 0.5) * 1.1 + 0.5;
	c = mix(c, vec3(l) * vec3(0.85, 0.9, 1.0), storm * 0.4);
	c = mix(c, c * vec3(0.9, 0.98, 1.08) + vec3(0.02, 0.03, 0.05), cold);
	c *= 1.0 - storm * 0.22;
	c += flash * vec3(0.75, 0.8, 0.95);
	vec2 q = uv - 0.5;
	float v = 1.0 - dot(q, q) * 1.15;
	c *= mix(1.0, v, 0.85);
	c = mix(c, vec3(0.55, 0.04, 0.04), clamp(danger * (1.0 - v) * 1.6, 0.0, 0.6));
	float g = fract(sin(dot(uv * 913.7 + fract(TIME) * 37.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (g - 0.5) * 0.035;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
