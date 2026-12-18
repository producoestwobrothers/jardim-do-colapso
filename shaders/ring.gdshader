shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col : source_color = vec3(1.0, 0.55, 0.25);
uniform float progress = 0.0;
uniform float alpha = 1.0;
uniform float thickness = 0.075;
uniform float glow = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = progress * 0.94;
	float th = thickness * (1.0 - progress * 0.55) + 0.008;
	float ring = exp(-pow((r - edge) / th, 2.0));
	float inner = (1.0 - smoothstep(0.0, max(edge, 0.001), r)) * 0.055;
	float n = 0.78 + 0.44 * vnoise(p * 7.0 + vec2(TIME * 3.0, -TIME * 2.0));
	float ang = atan(p.y, p.x);
	float rays = 0.85 + 0.15 * sin(ang * 18.0 + TIME * 6.0);
	ALBEDO = col * (ring * 2.8 + inner * 2.0) * n * rays * glow;
	ALPHA = clamp(ring * 1.3 + inner, 0.0, 1.0) * alpha;
}
