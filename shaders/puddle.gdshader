// Puddles along the street. They grow while it rains and dry up after
// (see scripts/life/weather.gd). UV is -1 to 1 across the puddle.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

// How full they are (0-1) and how hard it's raining (0-1).
uniform float wet = 0.0;
uniform float rain = 0.0;

varying vec3 world_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Rings from drops, one per little square, on and off.
vec2 rings(vec2 p, float t) {
	vec2 cell = floor(p);
	float when = t + hash(cell) * 7.0;
	float turn = floor(when);
	vec2 mid = 0.3 + 0.4 * vec2(hash(cell + turn), hash(cell - turn - 3.0));
	vec2 d = fract(p) - mid;
	float r = length(d);
	float age = fract(when);
	float w = sin((r - age * 0.45) * 55.0) * smoothstep(0.07, 0.0, abs(r - age * 0.45)) * (1.0 - age);
	return d / max(r, 0.001) * w;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(UV) + (vnoise(world_pos.xz * 1.6) - 0.5) * 0.7;
	float size = mix(0.15, 0.85, wet);
	float a = smoothstep(size, size - 0.12, d) * smoothstep(0.02, 0.3, wet);
	vec2 bump = (rings(world_pos.xz * 4.0, TIME * 1.4) + rings(world_pos.xz * 5.3 + 7.0, TIME * 1.7)) * rain;
	vec3 n = normalize(vec3(bump.x * 0.35, 1.0, bump.y * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = vec3(0.11, 0.135, 0.17);
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
	// More like a mirror when you look along it
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = a * mix(0.68, 0.94, glance);
}
