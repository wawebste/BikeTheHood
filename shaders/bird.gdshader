// Little birds (assets/bird_robin.glb): folds the wings while they hop around
// and flaps them when they fly. Vertex alpha: 0.6 left wing, 0.4 right wing.
// Instance custom data: x = flying (0-1), y = the bird's own beat.
shader_type spatial;
render_mode cull_disabled;

// Where the left wing is fixed (the right one mirrors it).
uniform vec3 shoulder = vec3(0.035, 0.11, 0.0);

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	if (COLOR.a < 0.8) {
		float side = COLOR.a > 0.5 ? 1.0 : -1.0;
		float fly = INSTANCE_CUSTOM.x;
		vec3 at = vec3(shoulder.x * side, shoulder.yz);
		vec3 p = VERTEX - at;
		float out_x = p.x * side;
		// Folded: lying back along the body. Flying: up and down.
		vec3 folded = vec3(0.012 + out_x * 0.12, -out_x * 0.12 - 0.01, p.z * 0.6 - out_x * 0.75);
		float a = sin(TIME * 26.0 + INSTANCE_CUSTOM.y * 6.28) * 0.95 + 0.15;
		vec3 open = vec3(out_x * cos(a), out_x * sin(a), p.z);
		vec3 q = mix(folded, open, fly);
		VERTEX = at + vec3(q.x * side, q.y, q.z);
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
	ALBEDO = to_linear(COLOR.rgb);
	ROUGHNESS = 0.85;
}
