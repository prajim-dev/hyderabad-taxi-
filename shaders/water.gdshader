// Painted lake water: layered ripples, sky reflection tint, foam at the shore.
shader_type spatial;
render_mode specular_schlick_ggx;

global uniform float night;
uniform vec3 deep : source_color = vec3(0.16, 0.33, 0.4);
uniform vec3 shallow : source_color = vec3(0.36, 0.55, 0.56);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float r = noise(p * 0.08 + TIME * 0.05) * 0.6 + noise(p * 0.3 - TIME * 0.12) * 0.4;
	float shore = smoothstep(0.85, 1.0, length(UV - 0.5) * 2.0);
	vec3 col = mix(deep, shallow, r * 0.6 + shore * 0.5);
	col = mix(col, col * vec3(0.3, 0.35, 0.55), night * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.08 + r * 0.1;
	METALLIC = 0.1;
	NORMAL_MAP = normalize(vec3(noise(p * 0.5 + TIME * 0.2) - 0.5, noise(p * 0.5 - TIME * 0.2) - 0.5, 4.0)) * 0.5 + 0.5;
}
