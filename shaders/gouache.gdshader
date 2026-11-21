// Gouache paint for central characters: the taxi, rival cars and story props.
// Opaque, flat colour bands with a soft painted edge, paper grain, a warm
// key light and a cool painted shadow, plus a rim of reflected sky.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.95, 0.76, 0.19, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.36, 0.58, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.92, 0.78, 1.0);
uniform float bands : hint_range(2.0, 6.0) = 3.0;
uniform float band_softness : hint_range(0.0, 0.5) = 0.18;
uniform float grain : hint_range(0.0, 0.3) = 0.08;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;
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
	// brush-stroke variation across the surface
	float n = noise(world_pos.xz * 3.0 + world_pos.y * 2.0) * 0.6 + noise(world_pos.xy * 9.0) * 0.4;
	ALBEDO = base_color.rgb * (1.0 - grain + grain * 2.0 * n);
	// a painted clear-coat: glossy panels pick up the warm sky at grazing angles
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 sky_tint = mix(vec3(0.55, 0.5, 0.45), vec3(0.85, 0.9, 1.0), clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, sky_tint, fres * gloss * 0.45);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float shade = ndl * ATTENUATION;
	float stepped = floor(shade * bands) / bands;
	float edge = smoothstep(0.0, band_softness, fract(shade * bands) / bands * bands);
	float painted = mix(stepped, stepped + 1.0 / bands, edge * 0.5);
	vec3 lit = mix(shadow_tint.rgb, vec3(1.0, 0.96, 0.9), clamp(painted, 0.0, 1.0));
	DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR / PI * 1.6;
	// a painted highlight blob rather than a physical specular
	vec3 h = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.92, 0.97, dot(NORMAL, h)) * gloss + smoothstep(0.7, 0.95, dot(NORMAL, h)) * gloss * 0.12;
	SPECULAR_LIGHT += vec3(spec) * LIGHT_COLOR * ATTENUATION;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * rim_strength;
	DIFFUSE_LIGHT += rim_color.rgb * rim * 0.25 * ATTENUATION;
}
