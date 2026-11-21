// Final look for the 3D world, drawn on a full-screen quad in front of the
// camera. It adds what the Mobile renderer leaves out and makes shapes read
// in depth: a cheap screen-space ambient occlusion from the depth buffer
// (corners, kerbs and the ground under cars darken), a light sharpen, colour
// grading, aerial perspective and a soft vignette.
// "quality" 0 = off, 1 = grade + sharpen, 2 = adds ambient occlusion.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform int quality = 2;
uniform float ao_strength : hint_range(0.0, 1.5) = 0.85;
uniform float ao_radius : hint_range(0.1, 2.0) = 0.7;      // metres
uniform float sharpen : hint_range(0.0, 1.0) = 0.35;
uniform vec3 warm : source_color = vec3(1.03, 0.99, 0.94);
uniform vec3 cool : source_color = vec3(0.92, 0.96, 1.04);
uniform float saturation = 1.06;
uniform float contrast = 1.06;
uniform float vignette = 0.28;
uniform float haze = 0.0;   // driver fatigue haze
uniform float boost = 0.0;  // nitro: radial speed blur at the edges of the view

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;   // OpenGL depth runs -1..1; Vulkan's runs 0..1
#endif
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// Grading works on display (gamma) values. The Mobile and Forward+ renderers
// hand this pass linear HDR colour, where the dark half of the picture sits
// below 0.2: a contrast pivot of 0.5 there pushed asphalt at dusk and night
// to pure black. OpenGL already gives display values.
vec3 to_display(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}
vec3 to_output(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;
	if (quality >= 1) {
		// sharpen: undo the softness of upscaling without ringing
		vec3 nb = texture(screen_tex, uv + vec2(px.x, 0.0)).rgb + texture(screen_tex, uv - vec2(px.x, 0.0)).rgb
			+ texture(screen_tex, uv + vec2(0.0, px.y)).rgb + texture(screen_tex, uv - vec2(0.0, px.y)).rgb;
		col = max(col + (col - nb * 0.25) * sharpen, vec3(0.0));
	}
	float dc = lin_depth(uv, INV_PROJECTION_MATRIX);
	if (quality >= 2 && dc < 120.0) {
		// ambient occlusion: sample a ring of depths around the pixel; nearer
		// neighbours (within the radius) mean this point sits in a crease
		float r_px = ao_radius / max(dc, 0.5) * VIEWPORT_SIZE.y * 0.6;
		r_px = clamp(r_px, 2.0, 40.0);
		// opposite samples in pairs: a flat wall seen at a grazing angle is
		// level with the average of each pair, so only real creases darken
		// (no speckle from depth precision on slanted planes)
		float occ = 0.0;
		float lo = 0.03 + dc * 0.004;
		for (int i = 0; i < 4; i++) {
			float a = float(i) * 0.785398 + 0.4;
			float rr = r_px * (0.6 + 0.4 * float(i % 2));
			vec2 o = vec2(cos(a), sin(a)) * rr * px;
			float d1 = lin_depth(uv + o, INV_PROJECTION_MATRIX);
			float d2 = lin_depth(uv - o, INV_PROJECTION_MATRIX);
			float diff = dc - 0.5 * (d1 + d2);
			occ += smoothstep(lo, lo + 0.3, diff) * (1.0 - smoothstep(ao_radius, ao_radius * 3.0, diff));
		}
		occ = occ / 4.0;
		col *= 1.0 - occ * ao_strength * (1.0 - smoothstep(60.0, 120.0, dc));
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
		col = to_display(col);
		// warm highlights, cool shadows, a touch more contrast
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col *= mix(cool, warm, smoothstep(0.15, 0.7, lum));
		col = mix(vec3(lum), col, saturation);
		col = (col - 0.5) * contrast + 0.5;
		// aerial perspective: distant things soften toward the haze
		col = mix(col, vec3(0.84, 0.84, 0.82), smoothstep(180.0, 700.0, dc) * 0.2 + haze * 0.35);
		vec2 c = uv - 0.5;
		col *= 1.0 - dot(c, c) * vignette;
		col = to_output(col);
	}
	ALBEDO = max(col, vec3(0.0));
}
