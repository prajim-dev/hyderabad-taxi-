// Painted Deccan sky: a soft gradient, a warm sun with a hazy halo, slow
// gouache-like clouds and a few stars at night. Clouds are skipped in the
// lighting (radiance) pass so ambient light stays cheap on phones.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.29, 0.53, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.91, 0.86, 0.78);
uniform vec3 ground_color : source_color = vec3(0.54, 0.49, 0.41);
uniform float night = 0.0;
uniform float cloud_cover = 0.45;
uniform float drift = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.12, h));
	// sun: a disk and a wide warm halo
	vec3 sd = LIGHT0_DIRECTION;
	float sdot = max(dot(d, sd), 0.0);
	vec3 sun_col = LIGHT0_COLOR;
	col += sun_col * pow(sdot, 12.0) * 0.25 * (1.0 - night);
	col += sun_col * smoothstep(0.9993, 0.9997, sdot) * 2.5 * (1.0 - night);
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		// clouds on a flat ceiling, thinning towards the horizon
		vec2 uv = d.xz / (h + 0.12) * 1.6 + vec2(drift, drift * 0.35);
		float c = fbm(uv);
		float cov = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, c);
		cov *= smoothstep(0.0, 0.18, h);
		// lit tops and cool painted undersides
		float lit = clamp(fbm(uv + sd.xz * 0.15) - c + 0.6, 0.0, 1.0);
		vec3 cloud = mix(mix(horizon_color, vec3(0.55, 0.58, 0.72), 0.45), vec3(1.0, 0.97, 0.92) * (0.6 + 0.6 * sun_col), lit);
		cloud = mix(cloud, vec3(0.12, 0.13, 0.2), night * 0.8);
		col = mix(col, cloud, cov * 0.85);
		// stars
		float st = step(0.9975, hash(floor(d.xz / (h + 0.3) * 160.0)));
		col += vec3(st) * night * (1.0 - cov) * smoothstep(0.1, 0.4, h);
	}
	COLOR = col;
}
