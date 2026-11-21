// Moving life in the sky and over the streets, all animated on the GPU so it
// costs one draw call per kind. kind 0 = birds circling (INSTANCE_CUSTOM:
// r radius, g speed, b phase, a bob), 1 = kites swaying on their strings,
// 2 = bunting pennants fluttering, 3 = tree crowns in the breeze.
shader_type spatial;
render_mode cull_disabled;

global uniform float night;
uniform int kind = 0;

varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
	vec4 c = INSTANCE_CUSTOM;
	if (kind == 0) {
		// flap: wing tips (|x| large) rise and fall
		float flap = sin(TIME * (7.0 + c.g * 3.0) + c.b * 6.28);
		VERTEX.y += abs(VERTEX.x) * flap * 0.9;
		// circle around the instance origin, facing along the path
		float a = TIME * c.g * 0.35 + c.b * 6.28;
		vec3 off = vec3(cos(a), 0.0, sin(a)) * c.r;
		vec3 fwd = normalize(vec3(-sin(a), 0.0, cos(a)));
		vec3 side = vec3(fwd.z, 0.0, -fwd.x);
		vec3 v = VERTEX;
		VERTEX = side * v.x + vec3(0.0, v.y, 0.0) + fwd * -v.z + off + vec3(0.0, sin(TIME * 0.7 + c.b * 9.0) * c.a, 0.0);
	} else if (kind == 1) {
		float sway = sin(TIME * 0.9 + c.b * 6.28) * 0.35 + sin(TIME * 2.3 + c.b * 3.0) * 0.08;
		float lift = sin(TIME * 0.6 + c.b * 4.0) * 1.2;
		// the string stays tied at the bottom (y = 0 in the mesh), the kite moves
		float k = clamp(VERTEX.y / 30.0, 0.0, 1.0);
		VERTEX.x += sway * VERTEX.y * 0.25;
		VERTEX.y += lift * k;
		VERTEX.z += sin(TIME * 3.1 + VERTEX.y * 0.4 + c.b * 5.0) * 0.25 * k;
	} else if (kind == 2) {
		// pennants hang from the string at y = 0 and flap below it
		float hang = clamp(-VERTEX.y / 0.5, 0.0, 1.0);
		VERTEX.z += sin(TIME * 5.0 + VERTEX.x * 1.7) * 0.18 * hang;
	} else if (kind == 3) {
		vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float top = clamp(VERTEX.y + 0.5, 0.0, 1.5);
		float s = sin(TIME * 1.3 + w.x * 0.11 + w.z * 0.07) * 0.05 + sin(TIME * 3.7 + w.x * 0.5) * 0.015;
		VERTEX.x += s * top;
		VERTEX.z += s * 0.6 * top;
	}
}

void fragment() {
	vec3 c = tint;
	if (kind == 0) {
		c = mix(c, vec3(0.05, 0.05, 0.08), night * 0.6);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
