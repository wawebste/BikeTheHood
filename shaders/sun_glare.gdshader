// Summer sun glare, drawn over the whole screen by SunGlare (scripts/sun_glare.gd):
// * a bright sun with soft rays when you look toward it (hidden behind houses and trees),
// * lens flare spots across the screen,
// * everything a bit washed out and warm, more when you face the sun,
// * heat shimmer over the far street.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

// Where the sun is on the screen (0-1), and whether it's in front of the camera.
uniform vec2 sun_uv = vec2(0.5, 0.2);
uniform float sun_in_front = 1.0;
// How much the camera faces the sun (0 = sun behind you, 1 = straight at it).
uniform float facing = 0.0;
// Overall strength (0 at night, 1 at midday in summer).
uniform float strength = 1.0;
uniform vec3 sun_color = vec3(1.0, 0.93, 0.78);
// How wobbly the hot air is far away (0 = off).
uniform float shimmer = 1.0;
// How much the bright parts wash out.
uniform float wash = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float sky_at(vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	// Reverse Z: the sky is at depth 0.
	return texture(depth_tex, uv).r < 0.000001 ? 1.0 : 0.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);

	// Heat shimmer: hot air wobbling over the ground far away.
	float depth = texture(depth_tex, uv).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, depth, 1.0);
	float dist = -view.z / view.w;
	float haze = smoothstep(18.0, 70.0, dist) * (1.0 - smoothstep(300.0, 600.0, dist)) * shimmer * strength;
	vec2 wobble = vec2(sin(uv.y * 260.0 + TIME * 6.0 + uv.x * 30.0), cos(uv.y * 190.0 - TIME * 4.5)) * 0.0011 * haze;
	vec3 col = textureLod(screen_tex, uv + wobble, 0.0).rgb;

	// Is the sun peeking out? (blocked by houses and tree leaves)
	float vis = 0.0;
	if (sun_in_front > 0.5) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vis += sky_at(sun_uv);
		vis += sky_at(sun_uv + vec2(6.0, 0.0) * px);
		vis += sky_at(sun_uv - vec2(6.0, 0.0) * px);
		vis += sky_at(sun_uv + vec2(0.0, 6.0) * px);
		vis += sky_at(sun_uv - vec2(0.0, 6.0) * px);
		vis += sky_at(sun_uv + vec2(14.0, 10.0) * px);
		vis += sky_at(sun_uv - vec2(14.0, 10.0) * px);
		vis /= 7.0;
	}

	// The sun: a hot core, a wide glow and slowly turning rays.
	vec2 dv = (uv - sun_uv) * aspect;
	float r = length(dv);
	float core = exp(-r * 22.0) * 3.0 + exp(-r * 6.0) * 0.6 + exp(-r * 2.0) * 0.18;
	float ang = atan(dv.y, dv.x);
	float rays = pow(abs(sin(ang * 6.0 + TIME * 0.04)), 16.0) * exp(-r * 4.0) * 0.6
		+ pow(abs(sin(ang * 11.0 - TIME * 0.03 + 1.3)), 24.0) * exp(-r * 2.5) * 0.3;
	vec3 flare = sun_color * (core + rays * (0.5 + 0.5 * vis));

	// Lens flare: colored rings and spots on a line through the middle of the screen.
	vec2 axis = vec2(0.5) - sun_uv;
	vec3 ghosts = vec3(0.0);
	ghosts += vec3(1.0, 0.75, 0.35) * smoothstep(0.05, 0.03, length((uv - (sun_uv + axis * 0.6)) * aspect)) * 0.10;
	ghosts += vec3(0.55, 1.0, 0.6) * smoothstep(0.03, 0.015, length((uv - (sun_uv + axis * 1.15)) * aspect)) * 0.12;
	ghosts += vec3(0.6, 0.7, 1.0) * smoothstep(0.11, 0.07, length((uv - (sun_uv + axis * 1.5)) * aspect)) * 0.06;
	float ring = length((uv - (sun_uv + axis * 2.1)) * aspect);
	ghosts += vec3(1.0, 0.55, 0.85) * smoothstep(0.02, 0.0, abs(ring - 0.16)) * 0.07;
	ghosts += vec3(1.0, 0.9, 0.6) * smoothstep(0.045, 0.02, length((uv - (sun_uv + axis * 1.8)) * aspect)) * 0.08;

	float lit = strength * vis;
	// Washed out and warm: brights bloom, and facing the sun fades everything a little.
	col += max(col - vec3(0.55), vec3(0.0)) * 0.6 * wash * strength;
	col = col * (1.0 + 0.08 * strength) + sun_color * 0.025 * strength;
	float face = facing * facing * strength * (0.35 + 0.65 * vis);
	col = mix(col, col * 0.85 + sun_color * 0.32, face * 0.35 * wash);
	col += flare * lit * sun_in_front + ghosts * lit * facing;
	// Only add the change. The screen picture used here has no see-through
	// things in it (clouds, water, rain, fireflies): replacing the whole
	// picture would wipe them out.
	ALBEDO = col - textureLod(screen_tex, uv, 0.0).rgb;
}
