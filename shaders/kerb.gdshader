// Road kerbs and footpaths, drawn from world position so one material serves
// the whole city. COLOR.rgb is the paint, COLOR.a picks the pattern:
//   a > 0.75  kerb with painted stripes (black and the paint colour, 1 m bands)
//   a > 0.25  plain kerb stone in the paint colour
//   else      footpath paving: square slabs with dusty joints
shader_type spatial;
render_mode cull_disabled;
global uniform float wet;

varying vec3 wpos;
varying vec4 col;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col = COLOR;
}

void fragment() {
	vec3 c = col.rgb;
	float rough = 0.9;
	if (col.a > 0.75) {
		float band = step(0.5, fract(UV.y / 2.0));
		c = mix(vec3(0.08, 0.08, 0.09), c, band);
		rough = 0.75;
	} else if (col.a < 0.25) {
		vec2 tile = wpos.xz / 0.9;
		vec2 f = abs(fract(tile) - 0.5);
		float joint = smoothstep(0.44, 0.49, max(f.x, f.y));
		float slab = hash(floor(tile));
		c *= 0.88 + 0.2 * slab;
		c = mix(c, c * 0.55, joint);
		// worn, dusty patches
		float dust = hash(floor(wpos.xz / 5.0));
		c = mix(c, vec3(0.62, 0.55, 0.45), step(0.8, dust) * 0.35);
	}
	ALBEDO = c * (1.0 - 0.25 * wet);
	ROUGHNESS = mix(rough, 0.35, wet * 0.6);
}
