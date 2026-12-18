shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 line_color : source_color = vec3(0.82, 0.90, 1.0);
uniform float hex_scale = 0.16;
uniform float line_width = 0.055;
uniform float alpha = 1.0;
uniform float spin = 0.35;
uniform float appear = 1.0;

varying vec3 mpos;

float hexedge(vec2 uv, float w) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(uv, s) - s * 0.5;
	vec2 b = mod(uv - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	float h = abs(g.x);
	h = max(h, abs(dot(g, vec2(0.5, 0.8660254))));
	h = max(h, abs(dot(g, vec2(-0.5, 0.8660254))));
	return smoothstep(0.5 - w, 0.5 - w * 0.25, h);
}

void vertex() {
	mpos = VERTEX;
}

void fragment() {
	vec3 p = normalize(mpos);
	float a = TIME * spin;
	float cs = cos(a);
	float sn = sin(a);
	p = vec3(p.x * cs - p.y * sn, p.x * sn + p.y * cs, p.z);
	vec3 w = pow(abs(p), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float e = hexedge(p.xy * hex_scale, line_width) * w.z
		+ hexedge(p.yz * hex_scale, line_width) * w.x
		+ hexedge(p.xz * hex_scale, line_width) * w.y;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0);
	vec3 col = line_color * (e * 2.3 + 0.025 * (1.0 - e)) * pulse;
	col += line_color * rim * 1.25;
	float al = clamp(e * 1.15 + rim * 0.5, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = clamp(al * alpha * appear, 0.0, 1.0);
}
