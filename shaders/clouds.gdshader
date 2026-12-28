// Clouds that drift across the sky. Drawn on a big ball around the camera,
// always behind everything else (see scripts/life/sky_life.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// How much of the sky they cover (0-1).
uniform float cover = 0.45;
uniform float strength = 0.8;
uniform vec3 bright : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.7, 0.75, 0.82);
uniform vec2 drift = vec2(0.0);

varying vec3 way;

void vertex() {
	way = VERTEX;
	vec4 p = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	p.z = p.w * 0.000001;  // as far away as it gets
	POSITION = p;
}

void fragment() {
	vec3 d = normalize(way);
	// A flat layer of clouds overhead: closer together toward the horizon
	vec2 p = d.xz / (max(d.y, 0.0) + 0.16);
	float n = texture(noise, p * 0.11 + drift).r * 0.62 + texture(noise, p * 0.31 + drift * 1.7 + 0.37).r * 0.27
			+ texture(noise, p * 0.9 + drift * 2.6).r * 0.11;
	float edge = 1.0 - cover;
	float a = smoothstep(edge * 0.62 + 0.16, edge * 0.62 + 0.34, n);
	float thick = smoothstep(edge * 0.62 + 0.24, edge * 0.62 + 0.55, n);
	ALBEDO = mix(bright, shade, thick * 0.8);
	ALPHA = a * strength * smoothstep(0.02, 0.22, d.y);
}
