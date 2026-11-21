// Open ground between the streets: dry Deccan scrub, dusty earth and tufts of
// grass, in broad painterly patches. Drawn from world position so the huge
// plane needs no texture. base is the district's own ground colour.
shader_type spatial;
global uniform float wet;

uniform vec3 base : source_color = vec3(0.62, 0.58, 0.46);
uniform float scrub = 0.5;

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
	vec2 p = wpos.xz;
	float big = noise(p / 60.0) * 0.6 + noise(p / 17.0) * 0.4;
	float fine = noise(p / 1.7);
	vec3 grass = vec3(0.42, 0.47, 0.28);
	vec3 earth = vec3(0.55, 0.42, 0.3);
	vec3 c = mix(base, grass, smoothstep(0.45, 0.75, big) * scrub);
	c = mix(c, earth, smoothstep(0.7, 0.95, 1.0 - big) * 0.45);
	c *= 0.88 + 0.22 * fine;
	ALBEDO = c * (1.0 - 0.22 * wet);
	ROUGHNESS = 1.0 - 0.3 * wet;
}
