shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;

uniform float aberration = 0.0;
uniform float radial_blur = 0.0;
uniform float flash = 0.0;
uniform vec4 flash_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float vignette = 0.35;
uniform float grain = 0.035;
uniform float desat = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float distort = 0.0;
uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_radius = -1.0;
uniform float shock_width = 0.08;
uniform float shock_strength = 0.0;
uniform float invert = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);

	// Onda de choque em anel (refração)
	float sd = length(uv - shock_center);
	float ring = exp(-pow((sd - shock_radius) / shock_width, 2.0)) * shock_strength;
	vec2 rdir = (uv - shock_center) / max(sd, 0.0001);
	uv -= rdir * ring * 0.035;

	// Distorção do domínio (ondulação)
	uv += vec2(sin(uv.y * 24.0 + TIME * 2.2), cos(uv.x * 20.0 - TIME * 1.8)) * 0.0032 * distort;

	// Aberração cromática
	float ca = (aberration * (0.35 + r) + ring * 0.5) * 0.012;
	vec3 col;
	col.r = texture(screen_tex, uv + c * ca).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - c * ca).b;

	// Blur radial
	if (radial_blur > 0.001) {
		vec3 acc = col;
		float tot = 1.0;
		for (int i = 1; i <= 8; i++) {
			float fi = float(i);
			float w = 1.0 - fi / 9.0;
			acc += texture(screen_tex, uv - c * (fi / 8.0) * radial_blur * 0.11).rgb * w;
			tot += w;
		}
		col = acc / tot;
	}

	// Dessaturação / tint
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), clamp(desat, 0.0, 1.0));
	col *= tint.rgb;
	col = mix(col, 1.0 - col, clamp(invert, 0.0, 1.0));

	// Grão
	float g = hash(floor(uv * vec2(1920.0, 1080.0) * 0.5) + fract(TIME) * 37.0) - 0.5;
	col += g * grain * (0.5 + (1.0 - lum));

	// Vinheta
	col *= mix(1.0, smoothstep(0.92, 0.22, r * 1.22), clamp(vignette, 0.0, 1.0));

	// Flash
	col += flash_col.rgb * flash;

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
