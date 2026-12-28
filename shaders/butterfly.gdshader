// Butterflies: two flapping wings that wander around the spot where they
// were put (see scripts/life/flyers.gd). All the moving is done here, so
// they cost next to nothing.
shader_type spatial;
render_mode cull_disabled;

varying vec3 tint;
varying float edge;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

vec3 path(float t, float id) {
	return vec3(sin(t * 0.7 + id * 9.0) * 1.1 + sin(t * 1.7 + id * 4.0) * 0.4,
			0.75 + sin(t * 1.1 + id * 5.0) * 0.35 + sin(t * 3.1 + id) * 0.1,
			cos(t * 0.6 + id * 7.0) * 1.0 + sin(t * 1.9 + id * 2.0) * 0.35);
}

void vertex() {
	vec3 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float id = hash(floor(home.x * 10.0) * 0.37 + floor(home.z * 10.0) * 0.73);
	float t = TIME * (0.8 + id * 0.4) + id * 40.0;
	vec3 at = path(t, id);
	vec3 ahead = path(t + 0.1, id) - at;
	ahead.y = 0.0;
	vec3 fwd = normalize(ahead + vec3(0.0001, 0.0, 0.0));
	vec3 side = cross(vec3(0.0, 1.0, 0.0), fwd);
	// Quick flaps with little glides in between
	float flap = sin(TIME * 17.0 + id * 30.0) * mix(0.25, 1.05, smoothstep(-0.3, 0.3, sin(t * 2.3))) + 0.35;
	float out_x = abs(VERTEX.x);
	vec3 p = side * sign(VERTEX.x) * out_x * cos(flap) + vec3(0.0, 1.0, 0.0) * out_x * sin(flap) + fwd * VERTEX.z;
	edge = UV.x;
	float pick = hash(id * 77.0);
	tint = pick < 0.35 ? vec3(0.95, 0.42, 0.05) : pick < 0.6 ? vec3(0.95, 0.85, 0.25) : pick < 0.8 ? vec3(0.25, 0.5, 0.95) : vec3(0.95, 0.95, 0.92);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(home + at + p, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(tint * tint, vec3(0.03, 0.02, 0.02), step(0.8, edge));
	EMISSION = ALBEDO * 0.25;
	ROUGHNESS = 0.8;
}
