// Painted story backdrop: a gouache sky gradient, a layered city skyline
// silhouette (minarets for the Old City, towers for tech districts, fort
// walls for Golconda), soft sun or moon, rain or fire glow, and paper grain.
shader_type canvas_item;

uniform vec3 sky_top : source_color = vec3(0.2, 0.18, 0.35);
uniform vec3 sky_low : source_color = vec3(0.95, 0.6, 0.4);
uniform vec3 land : source_color = vec3(0.12, 0.1, 0.16);
uniform int skyline = 0;     // 0 old city, 1 lake, 2 towers, 3 fort, 4 interior
uniform float rain = 0.0;
uniform float fire = 0.0;
uniform float sun_y = 0.35;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float silhouette(float x, int kind, float layer) {
	float h = 0.0;
	float cell = floor(x * (18.0 + layer * 10.0));
	float r = hash(cell + layer * 31.0);
	if (kind == 0) {
		h = 0.12 + r * 0.08;
		// Charminar-like minarets near the centre
		float c = abs(x - 0.5);
		if (layer < 0.5) {
			h = max(h, step(c, 0.08) * 0.32);
			h = max(h, (step(abs(c - 0.075), 0.006)) * 0.52);
			h = max(h, step(c, 0.03) * 0.38);
		}
		h = max(h, step(0.93, r) * 0.24);   // distant minarets
	} else if (kind == 1) {
		h = 0.05 + r * 0.04;
		if (layer < 0.5) h = max(h, step(abs(x - 0.62), 0.01) * 0.25 + step(abs(x - 0.62), 0.025) * 0.06);
	} else if (kind == 2) {
		h = 0.15 + r * r * 0.45;
	} else if (kind == 3) {
		h = 0.08 + step(fract(x * 60.0), 0.5) * 0.015 + smoothstep(0.7, 0.4, abs(x - 0.4)) * 0.25;
	} else {
		h = 0.0;
	}
	return h * (1.0 - layer * 0.35);
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;
	vec3 col = mix(sky_low, sky_top, smoothstep(0.1, 0.95, y));
	// sun or moon
	float d = length((uv - vec2(0.72, 1.0 - sun_y)) * vec2(1.6, 1.0));
	col += vec3(1.0, 0.85, 0.6) * smoothstep(0.09, 0.05, d) * 0.6 + vec3(1.0, 0.7, 0.4) * smoothstep(0.4, 0.0, d) * 0.15;
	// skyline layers, far to near
	for (int i = 2; i >= 0; i--) {
		float layer = float(i);
		float h = silhouette(uv.x, skyline, layer) + 0.08;
		vec3 lc = mix(land, sky_low, layer * 0.3);
		col = mix(col, lc, step(y, h + layer * 0.05));
		// lit windows
		if (skyline != 4 && y < h + layer * 0.05) {
			vec2 w = floor(vec2(uv.x * 160.0, y * 90.0));
			col += vec3(1.0, 0.75, 0.4) * step(0.94, h2(w + layer)) * 0.35 * (1.0 - layer * 0.4);
		}
	}
	if (skyline == 4) {
		// interior: warm wall, a window, a hanging bulb
		col = mix(vec3(0.35, 0.25, 0.2), vec3(0.6, 0.45, 0.32), y);
		col = mix(col, sky_low, step(abs(uv.x - 0.7), 0.12) * step(abs(y - 0.6), 0.18));
		col += vec3(1.0, 0.8, 0.5) * smoothstep(0.25, 0.0, length(uv - vec2(0.3, 0.2))) * 0.5;
	}
	col += vec3(1.0, 0.4, 0.1) * fire * smoothstep(0.5, 0.0, y) * (0.6 + 0.4 * sin(TIME * 7.0 + uv.x * 20.0));
	// rain streaks
	float streak = step(0.985, h2(vec2(floor(uv.x * 220.0), floor((uv.y + TIME * 1.6) * 30.0 + uv.x * 40.0))));
	col = mix(col, vec3(0.8, 0.85, 0.95), streak * rain * 0.5);
	// brush texture and paper grain
	col *= 0.92 + 0.08 * h2(floor(uv * vec2(90.0, 60.0)));
	col += (h2(uv * 900.0) - 0.5) * 0.05;
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.8;
	COLOR = vec4(col, 1.0);
}
