// Asphalt with painted lane lines. UV.x runs across the road (0..1),
// UV.y along it in metres. lanes: 0 = none, 1 = centre dashes, 2 = dashes + edges.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 asphalt : source_color = vec3(0.24, 0.23, 0.25);
uniform int lanes = 2;
uniform float worn = 0.3;
global uniform float wet;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	// texture in world space, so overlapping road pieces at a junction match
	// exactly; road markings and lane wear fade out near each piece's ends
	float ends = COLOR.r;
	vec2 w = wpos.xz;
	float n = noise(w * 0.9) * 0.5 + noise(w * 4.5) * 0.5;
	vec3 col = asphalt * (0.85 + 0.3 * n);
	float paint = 0.0;
	if (lanes >= 1) {
		float centre = step(abs(uv.x - 0.5), 0.012) * step(fract(uv.y / 6.0), 0.5);
		paint = max(paint, centre);
	}
	if (lanes >= 2) {
		float edge = step(abs(uv.x - 0.06), 0.01) + step(abs(uv.x - 0.94), 0.01);
		paint = max(paint, edge);
	}
	paint *= 1.0 - worn * noise(uv * vec2(20.0, 1.5));
	paint *= ends;
	// tyre-polished wheel tracks in each lane: darker and a little shinier
	float lanes_n = lanes >= 2 ? 4.0 : 2.0;
	float lane_u = fract(uv.x * lanes_n);
	float track = smoothstep(0.12, 0.2, abs(lane_u - 0.5)) * (1.0 - smoothstep(0.32, 0.4, abs(lane_u - 0.5)));
	track *= ends;
	col *= 1.0 - track * 0.1;
	// repair patches and oil drips
	vec2 cellp = floor(w / 5.0);
	vec2 cf = fract(w / 5.0);
	float patch = step(0.9, hash(cellp)) * step(0.15, cf.x) * step(cf.x, 0.75) * step(0.2, cf.y) * step(cf.y, 0.7);
	col = mix(col, asphalt * 0.75, patch * 0.6);
	float oil = smoothstep(0.35, 0.0, length(fract(w / 2.5) - 0.5)) * step(0.9, hash(floor(w / 2.5) + 3.1));
	col *= 1.0 - oil * 0.3;
	col = mix(col, vec3(0.92, 0.9, 0.84), paint);
	// dusty kerb edges
	col = mix(col, vec3(0.55, 0.5, 0.44), (smoothstep(0.03, 0.0, uv.x) + smoothstep(0.97, 1.0, uv.x)) * ends);
	// monsoon: wet asphalt goes darker and glossy, with standing water in the
	// wheel tracks and dips first
	float pool = smoothstep(0.55, 0.8, noise(w * 0.35)) * wet;
	col *= 1.0 - 0.26 * wet;
	col = mix(col, vec3(0.16, 0.17, 0.19), pool * 0.5);
	ALBEDO = col;
	ROUGHNESS = mix(0.92 - paint * 0.3 - track * 0.12, 0.26, clamp(wet * 0.75 + pool * 0.4 + track * wet * 0.2, 0.0, 0.95));
	SPECULAR = 0.5 + 0.3 * wet;
}
