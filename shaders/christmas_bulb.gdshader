shader_type spatial;
// Christmas light bulbs. Every bulb is one instance of a MultiMesh made by
// scripts/christmas_lights.gd. The color comes from the instance color, and
// INSTANCE_CUSTOM says how the bulb blinks:
//   r = a random number for this bulb (0-1)
//   g = where the bulb is along its string (0, 1, 2 ... bulbs)
//   b = how the string blinks (see the PATTERN numbers below)
// The DayNight node sets "lights_on" (0 by day, 1 at night).

render_mode cull_back, specular_schlick_ggx;

uniform float lights_on : hint_range(0.0, 1.0) = 0.0;
// How bright the bulbs glow at night (high enough to bloom with glow on).
uniform float night_glow = 4.0;
// A little glow by day, so they still read as colored bulbs.
uniform float day_glow = 0.35;

// PATTERN numbers (keep in step with christmas_lights.gd)
// 0 steady, 1 twinkle, 2 chase, 3 blink every other bulb,
// 4 rainbow color wave, 5 icicle sparkle, 6 slow breathing fade

varying vec4 v_custom;

vec3 hue(float h) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return k * k * (3.0 - 2.0 * k);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float rnd = v_custom.r;
	float idx = v_custom.g;
	int pattern = int(v_custom.b * 10.0 + 0.5);
	vec3 col = COLOR.rgb;
	float b = 1.0;
	float t = TIME;
	if (pattern == 1) {
		// Twinkle: each bulb fades down now and then on its own clock
		float w = sin(t * (0.8 + rnd * 1.6) + rnd * 40.0);
		b = 0.3 + 0.7 * smoothstep(-0.6, 0.4, w);
	} else if (pattern == 2) {
		// Chase: a run of light that runs along the string
		float step_ = floor(t * 5.0);
		b = mod(idx + step_, 4.0) < 1.5 ? 1.0 : 0.18;
	} else if (pattern == 3) {
		// Every other bulb, swapping once a second
		float flip = mod(floor(t * 1.1), 2.0);
		b = mod(idx + flip, 2.0) < 0.5 ? 1.0 : 0.12;
	} else if (pattern == 4) {
		// Rainbow wave that rolls along the string
		col = hue(fract(t * 0.12 - idx * 0.045));
	} else if (pattern == 5) {
		// Icicles: soft white with quick sparkles running down
		float s = fract(t * 0.6 + rnd * 7.0 - idx * 0.08);
		b = 0.45 + 0.55 * smoothstep(0.85, 1.0, s) + 0.25 * sin(t * 3.0 + rnd * 20.0) * 0.5;
	} else if (pattern == 6) {
		// Slow breathing, half the bulbs out of step with the other half
		b = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 1.2 + mod(idx, 2.0) * 3.14159));
	}
	float on = lights_on;
	ALBEDO = col * mix(0.75, 0.25, on);
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	EMISSION = col * mix(day_glow, night_glow * b, on);
}
