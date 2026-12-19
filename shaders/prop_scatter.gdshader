// Used by PropScatter for props that move or light up:
// * yard inflatables wobble in the wind and glow softly from inside at night,
// * a jack-o'-lantern's carved face glows at night.
// Colors come from the vertex colors (sRGB), like PropScatter's plain material.
// `night` is set for every copy at once by PropScatter.set_night() (DayNight calls it).
shader_type spatial;
render_mode cull_disabled;

// How far the top of the prop sways, in meters (0 = it doesn't move).
uniform float wobble = 0.0;
// The prop's height, so the bottom stays put and the top sways most.
uniform float height = 2.0;
// How bright it glows at night (0 = no glow).
uniform float glow = 0.0;
// The glow color. Negative means "its own color" (inflatables lit from inside).
uniform vec3 glow_color = vec3(-1.0);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float roughness = 0.6;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	if (wobble > 0.0) {
		// Each copy sways on its own beat.
		vec3 spot = MODEL_MATRIX[3].xyz;
		float beat = spot.x * 0.37 + spot.z * 0.53;
		float k = clamp(VERTEX.y / height, 0.0, 1.0);
		k *= k;
		float t = TIME;
		VERTEX.x += (sin(t * 1.3 + beat) * 0.6 + sin(t * 2.9 + beat * 1.7) * 0.4) * wobble * k;
		VERTEX.z += sin(t * 1.1 + beat * 0.7 + 1.0) * 0.5 * wobble * k;
		// A little puff as the fan pushes air in.
		VERTEX.xz *= 1.0 + sin(t * 0.8 + beat) * 0.012 * k;
	}
}

void fragment() {
	vec3 albedo = to_linear(COLOR.rgb);
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	if (glow > 0.0 && night > 0.0) {
		vec3 tint = glow_color.r < 0.0 ? albedo : glow_color;
		EMISSION = tint * glow * night;
	}
}
