// Painted-realism post-process for the world. Drawn on a full-screen quad in
// front of the camera. A small Kuwahara filter flattens detail into brush
// patches, depth edges add a soft ink line, then warm/cool grading and paper
// grain. "quality" 0 = off, 1 = cheap (grade + grain + edges), 2 = full brush.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform int quality = 2;
uniform float brush_radius : hint_range(1.0, 4.0) = 2.0;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec3 ink_color : source_color = vec3(0.16, 0.13, 0.2);
uniform vec3 warm : source_color = vec3(1.04, 0.98, 0.9);
uniform vec3 cool : source_color = vec3(0.86, 0.92, 1.06);
uniform float saturation = 1.08;
uniform float grain = 0.035;
uniform float vignette = 0.35;
uniform float haze = 0.0;   // driver fatigue haze
uniform float boost = 0.0;  // nitro: radial speed blur at the edges of the view

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 kuwahara(vec2 uv, vec2 px) {
	vec3 m[4]; vec3 s[4];
	for (int k = 0; k < 4; k++) { m[k] = vec3(0.0); s[k] = vec3(0.0); }
	int r = int(brush_radius);
	float n = float((r + 1) * (r + 1));
	for (int j = -r; j <= 0; j++) {
		for (int i = -r; i <= 0; i++) {
			vec3 c0 = texture(screen_tex, uv + vec2(float(i), float(j)) * px).rgb;
			vec3 c1 = texture(screen_tex, uv + vec2(float(-i), float(j)) * px).rgb;
			vec3 c2 = texture(screen_tex, uv + vec2(float(i), float(-j)) * px).rgb;
			vec3 c3 = texture(screen_tex, uv + vec2(float(-i), float(-j)) * px).rgb;
			m[0] += c0; s[0] += c0 * c0;
			m[1] += c1; s[1] += c1 * c1;
			m[2] += c2; s[2] += c2 * c2;
			m[3] += c3; s[3] += c3 * c3;
		}
	}
	float best = 1e9; vec3 col = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec3 mean = m[k] / n;
		vec3 var = abs(s[k] / n - mean * mean);
		float sv = var.r + var.g + var.b;
		if (sv < best) { best = sv; col = mean; }
	}
	return col;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;
	if (quality >= 2) {
		// a lighter brush than before: strong Kuwahara "boils" as the camera moves
		col = mix(col, kuwahara(uv, px), 0.6);
	}
	if (boost > 0.01) {
		// nitro: streak the edges of the view toward the centre
		vec2 to_c = uv - 0.5;
		float edge_k = smoothstep(0.12, 0.55, length(to_c)) * boost;
		vec3 acc = col;
		for (int i = 1; i <= 6; i++) {
			acc += texture(screen_tex, uv - to_c * float(i) * 0.012 * edge_k).rgb;
		}
		col = mix(col, acc / 7.0, edge_k);
		col *= 1.0 + vec3(0.04, 0.06, 0.12) * edge_k;
	}
	if (quality >= 1) {
		// depth edges -> soft ink
		float dc = lin_depth(uv, INV_PROJECTION_MATRIX);
		float dx = abs(lin_depth(uv + vec2(px.x * 1.5, 0.0), INV_PROJECTION_MATRIX) - dc);
		float dy = abs(lin_depth(uv + vec2(0.0, px.y * 1.5), INV_PROJECTION_MATRIX) - dc);
		float edge = smoothstep(0.04, 0.18, (dx + dy) / max(dc, 0.5) * 6.0) * (1.0 - smoothstep(60.0, 220.0, dc));
		col = mix(col, ink_color, edge * edge_strength);
		// warm lights, cool shadows
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col *= mix(cool, warm, smoothstep(0.15, 0.7, lum));
		col = mix(vec3(lum), col, saturation);
		// aerial perspective: distant things soften toward the sky colour
		col = mix(col, vec3(0.86, 0.84, 0.8), smoothstep(150.0, 600.0, dc) * 0.25 + haze * 0.35);
		// paper grain and vignette
		col += (hash(floor(uv * VIEWPORT_SIZE)) - 0.5) * grain;   // paper grain stays put, no shimmer
		vec2 c = uv - 0.5;
		col *= 1.0 - dot(c, c) * vignette;
	}
	ALBEDO = col;
}
