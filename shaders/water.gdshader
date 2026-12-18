shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 deep_col : source_color = vec3(0.05, 0.16, 0.3);
uniform vec3 shallow_col : source_color = vec3(0.16, 0.48, 0.62);
uniform vec3 foam_col : source_color = vec3(0.86, 0.95, 0.98);
uniform float alpha = 0.86;

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	VERTEX.y += sin(w.x * 0.35 + TIME * 1.3) * 0.05 + cos(w.z * 0.3 + TIME * 1.1) * 0.05;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float fres = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.0);
	float rip = sin(wpos.x * 0.9 + TIME * 1.7) * cos(wpos.z * 0.8 - TIME * 1.2);
	float rip2 = sin((wpos.x + wpos.z) * 1.9 - TIME * 2.4);
	vec3 col = mix(deep_col, shallow_col, 0.35 + 0.22 * rip);
	col = mix(col, vec3(0.68, 0.82, 0.96), clamp(fres * 0.75 + 0.1, 0.0, 1.0));
	float sparkle = smoothstep(0.82, 1.0, rip * rip2);
	col += foam_col * sparkle * 0.35;
	ALBEDO = col;
	ROUGHNESS = 0.08;
	METALLIC = 0.15;
	SPECULAR = 0.7;
	EMISSION = col * 0.14;
	ALPHA = clamp(alpha + fres * 0.1, 0.0, 0.96);
}
