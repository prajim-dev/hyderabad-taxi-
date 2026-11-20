// Asphalt with painted lane lines. UV.x runs across the road (0..1),
// UV.y along it in metres. lanes: 0 = none, 1 = centre dashes, 2 = dashes + edges.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 asphalt : source_color = vec3(0.24, 0.23, 0.25);
uniform int lanes = 2;
uniform float worn = 0.3;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	float n = noise(uv * vec2(8.0, 0.6)) * 0.5 + noise(uv * vec2(40.0, 3.0)) * 0.5;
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
	col = mix(col, vec3(0.92, 0.9, 0.84), paint);
	// dusty kerb edges
	col = mix(col, vec3(0.55, 0.5, 0.44), smoothstep(0.03, 0.0, uv.x) + smoothstep(0.97, 1.0, uv.x));
	ALBEDO = col;
	ROUGHNESS = 0.92 - paint * 0.3;
}
