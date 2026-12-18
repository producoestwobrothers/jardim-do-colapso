shader_type spatial;

uniform vec3 base_col : source_color = vec3(0.13, 0.09, 0.07);
uniform vec3 hot_col : source_color = vec3(1.0, 0.42, 0.08);
uniform float heat = 1.0;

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
	vec3 p = mpos;
	float n = vnoise3(p * 0.8 + vec3(0.0, TIME * 0.5, 0.0));
	float n2 = vnoise3(p * 2.1 - vec3(TIME * 0.3));
	float edge = smoothstep(0.48, 0.58, n) * (1.0 - smoothstep(0.58, 0.68, n));
	float blaze = smoothstep(0.55, 0.85, n2) * 0.6;
	ALBEDO = base_col * (0.65 + 0.7 * n);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = hot_col * (edge * 7.0 + blaze + 0.2) * heat;
}
