// Asphalt and concrete that look worn and walked on, for the streets and
// sidewalks (the StreetNetwork's road, curb and sidewalk surfaces).
//
// The flat color from the model gets soft darker and lighter blotches
// (patches, old stains, sun-bleached spots), a speckle of little stones up
// close and, on the road, darker smudges where the tires go. Worked out
// from where it is in the world, so nothing repeats and no textures load.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float roughness = 0.9;
// Blotches a few meters across.
uniform float blotches : hint_range(0.0, 0.5) = 0.08;
// Little stones (asphalt has more than concrete).
uniform float speckle : hint_range(0.0, 0.5) = 0.08;
// How big the little stones are, in meters.
uniform float speckle_size = 0.03;
// A few darker stains here and there (oil drips, old puddles).
uniform float stains : hint_range(0.0, 0.5) = 0.0;
// How wet the rain made it (0-1, see scripts/life/weather.gd).
uniform float wet : hint_range(0.0, 1.0) = 0.0;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float px = length(fwidth(p));
	vec3 col = albedo.rgb;
	float b = vnoise(p / 7.0) * 0.6 + vnoise(p / 2.3 + 9.0) * 0.4;
	col *= 1.0 + (b - 0.5) * 2.0 * blotches;
	float s = stains * smoothstep(0.8, 0.9, vnoise(p / 1.6 + 31.0));
	col *= 1.0 - s;
	float near = 1.0 - smoothstep(speckle_size * 0.6, speckle_size * 2.5, px);
	float grain = hash(floor(p / speckle_size));
	col *= 1.0 + (grain - 0.5) * 2.0 * speckle * near;
	// Wet pavement is darker, and shinier where the water sits.
	float soak = clamp(wet * 1.6 - vnoise(p / 1.9 + 5.0) * 0.6, 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.68, soak);
	ROUGHNESS = mix(roughness, mix(0.5, 0.16, vnoise(p / 3.1 + 17.0)), soak);
}
