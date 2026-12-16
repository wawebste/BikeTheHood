// Lawn grass with some life in it, for the hilly ground (Terrain) and the
// grass strip between the curb and the sidewalk.
//
// The flat grass color (picked on the Terrain or the Season node) gets:
//   * big soft patches, some a little greener and some a little drier,
//   * darker clumps and clover spots a meter or two across,
//   * a fine grain up close, so it reads as grass and not paint,
//   * in the fall, loose leaves scattered over it (fallen_leaves), thicker
//     in some places than others.
// It's all worked out from where the ground is in the world, so there are
// no textures to load and nothing repeats in a grid you can spot.
shader_type spatial;
render_mode cull_disabled;

// The Terrain paints grass and dirt into the vertex colors (sRGB). Off: use base_color.
uniform bool use_vertex_color = true;
uniform vec4 base_color : source_color = vec4(0.56, 0.55, 0.32, 1.0);
uniform float roughness = 0.95;
// How strong the patches, clumps and grain are (0 = flat color, like before).
uniform float variation : hint_range(0.0, 2.0) = 1.0;
// 0 = no leaves, 1 = the lawn is well covered (autumn).
uniform float fallen_leaves : hint_range(0.0, 1.0) = 0.0;
uniform vec4 leaf_gold : source_color = vec4(0.86, 0.62, 0.18, 1.0);
uniform vec4 leaf_orange : source_color = vec4(0.84, 0.42, 0.12, 1.0);
uniform vec4 leaf_red : source_color = vec4(0.66, 0.20, 0.10, 1.0);
uniform vec4 leaf_brown : source_color = vec4(0.50, 0.32, 0.15, 1.0);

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
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = use_vertex_color ? to_linear(COLOR.rgb) : base_color.rgb;
	// The Terrain puts how grassy the ground is in the alpha (0 = bare dirt,
	// like the construction site).
	float grassy = use_vertex_color ? COLOR.a : 1.0;
	vec2 p = world_pos.xz;
	// How many meters one pixel covers here: fine detail fades out with distance.
	float px = length(fwidth(p));
	vec3 dirt = col;

	// Big soft patches: a little drier (yellower) in places, a little lusher in others.
	float big = vnoise(p / 13.0) * 0.65 + vnoise(p / 5.3 + 17.0) * 0.35;
	vec3 dry = col * vec3(1.15, 1.07, 0.8);
	vec3 lush = col * vec3(0.78, 0.96, 0.78);
	col = mix(col, mix(lush, dry, smoothstep(0.25, 0.75, big)), 0.75 * variation);
	// Darker clumps and clover spots.
	float clump = vnoise(p / 1.7 + 41.0);
	col *= 1.0 - 0.16 * variation * smoothstep(0.5, 0.85, clump);
	float clover = smoothstep(0.78, 0.84, vnoise(p / 0.9 + 7.0));
	col = mix(col, col * vec3(0.78, 0.92, 0.80), clover * 0.6 * variation);
	// Fine grain (blades), only up close.
	float grain = vnoise(p * 9.0) * 0.6 + vnoise(p * 23.0) * 0.4;
	float near = 1.0 - smoothstep(0.02, 0.08, px);
	col *= 1.0 + (grain - 0.5) * 0.22 * variation * near;

	// Bare dirt: lumpy light and dark patches, little clods and stones,
	// and tire tracks from the trucks, instead of grass.
	if (grassy < 0.999) {
		float lumps = vnoise(p / 3.1 + 5.0) * 0.6 + vnoise(p / 0.8 + 9.0) * 0.4;
		vec3 d = dirt * (0.82 + 0.36 * lumps);
		float clod = smoothstep(0.74, 0.8, vnoise(p * 3.3 + 2.0));
		d = mix(d, dirt * 0.62, clod * near * 0.8);
		float stone = smoothstep(0.82, 0.86, vnoise(p * 6.1 + 31.0));
		d = mix(d, vec3(0.32, 0.31, 0.29), stone * near * 0.7);
		col = mix(d, col, grassy);
	}

	// Fallen leaves: at most one leaf per little square, at a random spot,
	// turned a random way. More in some places (where the wind left them).
	if (fallen_leaves > 0.001) {
		float patchy = smoothstep(0.2, 0.85, vnoise(p / 6.0 + 3.0));
		float density = clamp(fallen_leaves * (0.25 + 1.1 * patchy), 0.0, 0.95) * (0.25 + 0.75 * grassy);
		float cell = 0.24;
		vec2 g = p / cell;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float h1 = hash(id);
		float h2 = hash(id + 13.7);
		float h3 = hash(id + 71.3);
		vec2 center = (vec2(h2, h3) - 0.5) * 0.35;
		float ang = h1 * 6.2832;
		vec2 q = f - center;
		q = vec2(cos(ang) * q.x - sin(ang) * q.y, sin(ang) * q.x + cos(ang) * q.y);
		float leaf = abs(q.x) / 0.36 + pow(abs(q.y) / 0.2, 1.4);  // pointed at both ends, < 1 inside
		float edge = max(px / cell * 0.7, 0.04);
		float inside = (1.0 - smoothstep(1.0 - edge, 1.0 + edge, leaf)) * step(h1 * 0.999 + 0.0005, density);
		float pick = fract(h1 * 7.31 + h2 * 3.17);
		vec3 lc = pick < 0.3 ? leaf_gold.rgb : pick < 0.6 ? leaf_orange.rgb : pick < 0.8 ? leaf_brown.rgb : leaf_red.rgb;
		lc *= 0.85 + 0.3 * h3;
		// Far away the single leaves are smaller than a pixel: blend in their
		// average color instead, so they don't sparkle.
		float far = smoothstep(0.05, 0.2, px);
		vec3 avg = (leaf_gold.rgb + leaf_orange.rgb + leaf_brown.rgb) / 3.0;
		vec3 near_col = mix(col, lc, inside);
		vec3 far_col = mix(col, avg, density * 0.24);
		col = mix(near_col, far_col, far);
	}

	ALBEDO = col;
	ROUGHNESS = roughness;
}
