shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col_a : source_color = vec3(0.18, 0.03, 0.35);
uniform vec3 col_b : source_color = vec3(0.85, 0.35, 1.0);
uniform float intensity = 2.6;
uniform float spin = 1.4;
uniform float turbulence = 2.6;
uniform float alpha = 1.0;
uniform float rim_power = 2.4;

varying vec3 mpos;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1, 0, 0));
	float n010 = hash31(i + vec3(0, 1, 0));
	float n110 = hash31(i + vec3(1, 1, 0));
	float n001 = hash31(i + vec3(0, 0, 1));
	float n101 = hash31(i + vec3(1, 0, 1));
	float n011 = hash31(i + vec3(0, 1, 1));
	float n111 = hash31(i + vec3(1, 1, 1));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void vertex() {
	mpos = VERTEX;
}

void fragment() {
	vec3 p = normalize(mpos);
	float t = TIME * spin;
	float n = vnoise3(p * turbulence + vec3(0.0, t, t * 0.3));
	float n2 = vnoise3(p * turbulence * 2.3 - vec3(t * 1.3, 0.0, t * 0.7));
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), rim_power);
	float swirl = smoothstep(0.35, 0.75, n);
	vec3 c = mix(col_a, col_b, swirl);
	c += col_b * (fres * 1.8 + smoothstep(0.55, 0.85, n2) * 0.8);
	ALBEDO = c * intensity * (0.55 + n * 0.8);
	ALPHA = clamp((0.30 + n * 0.55 + fres * 0.6) * alpha, 0.0, 1.0);
}
