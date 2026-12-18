shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 col_a : source_color = vec3(0.82, 0.16, 0.22);
uniform vec3 col_b : source_color = vec3(0.42, 0.2, 0.78);
uniform vec3 gold : source_color = vec3(1.0, 0.86, 0.55);

void vertex() {
	float w = UV.x;
	VERTEX.z += sin(UV.x * 7.0 - TIME * 5.0) * 0.26 * w + sin(UV.x * 13.0 - TIME * 8.0) * 0.08 * w;
	VERTEX.y += sin(UV.x * 5.0 - TIME * 4.0) * 0.1 * w;
}

void fragment() {
	vec2 uv = UV;
	vec3 c = mix(col_a, col_b, smoothstep(0.0, 1.0, uv.x));
	float emblem = 1.0 - smoothstep(0.2, 0.25, length((uv - vec2(0.5, 0.5)) * vec2(1.5, 1.0)));
	float ring = smoothstep(0.05, 0.0, abs(length((uv - vec2(0.5, 0.5)) * vec2(1.5, 1.0)) - 0.3));
	c = mix(c, gold, clamp(emblem + ring * 0.8, 0.0, 1.0));
	c *= 0.88 + 0.22 * sin(uv.x * 9.0 - TIME * 5.0);
	ALBEDO = c * 1.15;
}
