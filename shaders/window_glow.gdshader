// Lit house windows at night (see scripts/life/window_lights.gd).
// Every window decides for itself when somebody turns the light on and off.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// How far the night lights are on (0-1, from DayNight).
uniform float dusk = 0.0;
// Hours since noon (8 = 8 PM, 13 = 1 AM).
uniform float evening = 8.0;
uniform float brightness = 1.5;
// Each house's own dice (0-1).
instance uniform float house = 0.5;

varying flat vec2 room;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9731.7);
}

void vertex() {
	room = UV2;
}

void fragment() {
	vec2 id = vec2(room.x, house);
	float used = step(hash(id), 0.68);
	// Someone comes home and turns it on somewhere around dusk...
	float on = smoothstep(0.0, 0.06, dusk - (0.12 + 0.75 * hash(id + 1.7)));
	// ...and it goes off at bedtime (9:30 PM to 1 AM), and a few come on early.
	float bed = 9.5 + 2.6 * hash(id + 5.3) + 1.0 * hash(vec2(house, 0.4));
	float late = 1.0 - smoothstep(bed, bed + 0.08, evening);
	float early = step(0.72, hash(id + 9.1)) * smoothstep(0.0, 0.1, evening - (16.6 + 1.2 * hash(id + 3.3)));
	float lit = used * on * max(late, early);
	// Some front rooms have the TV on.
	float tv = room.y * step(0.62, hash(vec2(house, 7.7))) * step(0.45, hash(id + 2.2));
	if (lit < 0.01) {
		discard;
	}
	vec3 warm = mix(vec3(1.0, 0.62, 0.26), vec3(1.0, 0.8, 0.52), hash(id + 4.4));
	float t = TIME + house * 50.0;
	float flick = 0.55 + 0.25 * hash(vec2(floor(t * 3.0), house)) + 0.2 * hash(vec2(floor(t * 1.3), house + 1.0));
	vec3 col = mix(warm, vec3(0.36, 0.56, 1.0) * flick, tv);
	// Curtains at the sides and a soft fall-off up from the lamp.
	float side = abs(UV.x - 0.5) * 2.0;
	float curtain = mix(1.0, 0.5, smoothstep(0.55, 0.75, side) * step(0.35, hash(id + 6.6)));
	float blind = step(0.7, hash(id + 8.8));
	float slats = mix(1.0, 0.75 + 0.25 * step(0.35, fract(UV.y * 11.0)), blind);
	float lamp = 0.72 + 0.4 * (1.0 - distance(UV, vec2(0.5, 0.35)));
	ALBEDO = col * brightness * curtain * slats * lamp * lit;
}
