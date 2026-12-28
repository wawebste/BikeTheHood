// Fireflies: little lights that drift over the lawns and blink on and off,
// each on its own beat (see scripts/life/flyers.gd).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

// How many are out (0 by day, 1 at night).
uniform float amount = 0.0;

varying float light;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	vec3 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float id = hash(floor(home.x * 10.0) * 0.37 + floor(home.z * 10.0) * 0.73);
	float t = TIME * 0.45 + id * 50.0;
	vec3 at = home + vec3(sin(t + id * 9.0) * 1.4, 0.9 + sin(t * 0.8 + id * 4.0) * 0.55, cos(t * 0.9 + id * 7.0) * 1.4);
	// Glow for a moment, then dark for a while
	float beat = fract(TIME * (0.22 + 0.1 * id) + id * 3.0);
	light = smoothstep(0.0, 0.1, beat) * (1.0 - smoothstep(0.22, 0.45, beat)) * step(id, amount);
	float size = 0.16 * step(0.01, light);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float glow = pow(max(0.0, 1.0 - d), 2.5) * 0.7 + smoothstep(0.28, 0.12, d) * 2.0;
	ALBEDO = vec3(0.75, 1.0, 0.25) * glow * light * 1.6;
}
