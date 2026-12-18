shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col : source_color = vec3(0.35, 0.85, 1.0);
uniform float alpha = 0.9;
uniform float progress = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float ring = smoothstep(0.98, 0.86, r) * smoothstep(0.52, 0.82, r);
	float swirl = 0.65 + 0.35 * sin(ang * 5.0 + TIME * 2.4 - r * 7.0);
	float core = (1.0 - smoothstep(0.0, 0.55, r)) * 0.30;
	float fade = 1.0 - smoothstep(0.85, 1.0, r);
	ALBEDO = col * (ring * swirl * 2.2 + core) * fade;
	ALPHA = clamp(ring * swirl + core, 0.0, 1.0) * alpha * fade;
}
