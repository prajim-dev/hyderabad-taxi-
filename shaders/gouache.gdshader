// Lit paint for every hand-built model: cars, people, animals and props.
// Physically lit (smooth shading, real specular and sky reflections) so
// shapes read in 3D, with a faint hand-painted grain kept in the albedo so
// the look stays warm instead of plasticky. "gloss" 0 = matte cloth or hide,
// 1 = polished car paint with a clear coat.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.95, 0.76, 0.19, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.36, 0.58, 1.0);   // kept for old callers
uniform float grain : hint_range(0.0, 0.3) = 0.05;
uniform float gloss : hint_range(0.0, 1.0) = 0.25;

varying vec3 world_pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// subtle surface variation: paint mottling on matte things, almost none on gloss
	float n = noise(world_pos.xz * 3.0 + world_pos.y * 2.0) * 0.6 + noise(world_pos.xy * 9.0) * 0.4;
	float g = grain * (1.0 - gloss * 0.8);
	ALBEDO = base_color.rgb * (1.0 - g + g * 2.0 * n);
	ROUGHNESS = mix(0.88, 0.22, gloss) + (n - 0.5) * 0.06;
	SPECULAR = mix(0.35, 0.6, gloss);
	METALLIC = 0.0;
	CLEARCOAT = smoothstep(0.45, 0.8, gloss);
	CLEARCOAT_ROUGHNESS = 0.12;
	// a soft rim so silhouettes separate from the background
	RIM = 0.25 + 0.2 * (1.0 - gloss);
	RIM_TINT = 0.5;
}
