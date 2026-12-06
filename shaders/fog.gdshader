// Rolling sea fog that hides the horizon unless someone is on lookout.
shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"

uniform vec2 rect_size = vec2(320.0, 800.0);
uniform float density = 1.0;
uniform float scroll = 0.0;

void fragment() {
	vec2 s = UV * rect_size;
	float n = sh_fbm(vec2(s.x + scroll * 0.5, s.y) * 0.006 + vec2(TIME * 0.03, 0.0));
	n += 0.5 * sh_fbm(s * 0.016 - vec2(TIME * 0.06, TIME * 0.02));
	float edge = smoothstep(0.0, 110.0, s.x);
	float a = density * edge * clamp(0.5 + n * 0.55, 0.0, 1.0);
	vec3 c = vec3(0.70, 0.75, 0.79) + (n - 0.5) * 0.16;
	COLOR = vec4(c, a);
}
