shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 craters[28];
uniform int crater_count = 0;

varying vec3 vcol;
varying vec2 wpos;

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

void vertex() {
	vcol = COLOR.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dip = 0.0;
	for (int i = 0; i < 28; i++) {
		if (i >= crater_count) break;
		vec4 c = craters[i];
		float d = distance(w.xz, c.xy);
		float t = clamp(1.0 - d / max(c.z, 0.001), 0.0, 1.0);
		float s = t * t * (3.0 - 2.0 * t);
		dip += c.w * s * (0.5 + 0.5 * t);
	}
	VERTEX.y -= dip;
	wpos = w.xz;
}

void fragment() {
	vec3 base = vcol;
	float n = vnoise(wpos * 0.33);
	float n2 = vnoise(wpos * 2.4 + 11.0);
	base *= 0.86 + 0.18 * n + 0.10 * n2;

	// Caminhos de terra
	float path = 0.0;
	float pa = 1.0 - smoothstep(1.2, 1.95, abs(wpos.x + sin(wpos.y * 0.14) * 0.9));
	pa *= smoothstep(30.0, 26.0, wpos.y) * smoothstep(-25.0, -21.0, wpos.y);
	path = max(path, pa);
	float pb = 1.0 - smoothstep(1.15, 1.9, abs(wpos.y + 30.5 - 0.04 * wpos.x + sin(wpos.x * 0.2) * 0.6));
	pb *= smoothstep(-42.0, -35.0, wpos.x) * smoothstep(32.0, 25.0, wpos.x);
	path = max(path, pb);
	vec3 dirt = vec3(0.66, 0.52, 0.33) * (0.8 + 0.3 * n2);
	base = mix(base, dirt, path * 0.85);

	// Cicatrizes das crateras
	float scorch = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 28; i++) {
		if (i >= crater_count) break;
		vec4 c = craters[i];
		float d = distance(wpos, c.xy);
		float t = d / max(c.z, 0.001);
		float sc = 1.0 - smoothstep(0.42, 1.08, t);
		scorch = max(scorch, sc);
		float r = exp(-pow((t - 0.98) * 8.0, 2.0)) * step(0.2, c.w);
		rim = max(rim, r);
	}
	base = mix(base, vec3(0.055, 0.045, 0.045), scorch * 0.92);
	base = mix(base, vec3(0.17, 0.13, 0.12), rim * 0.45);

	ALBEDO = base;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	EMISSION = vec3(1.0, 0.42, 0.10) * rim * 0.22 * (0.55 + 0.45 * sin(TIME * 2.6 + wpos.x * 0.7));
}
