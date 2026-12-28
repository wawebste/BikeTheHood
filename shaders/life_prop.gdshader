// Used by LifeKit for flags, chimes, pinwheels, yard sale tables and other
// small props that are drawn in one go. Colors come from the vertex colors
// (sRGB). The vertex alpha says how a part moves in the wind:
//   1 stays put, 0.75 ripples like cloth, 0.5 spins (a pinwheel, facing +Z),
//   0.25 swings from its pivot (a wind chime).
shader_type spatial;
render_mode cull_disabled;

// Where the moving part is held.
uniform vec3 pivot = vec3(0.0);
// How windy it is (Season's wind setting).
uniform float breeze = 1.0;
// Lights it a little by itself, for things deep in the shade.
uniform float lift = 0.0;
uniform float roughness = 0.75;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	float part = COLOR.a;
	// Each copy moves on its own beat.
	vec3 spot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float beat = spot.x * 0.71 + spot.z * 1.13;
	float t = TIME;
	float gust = 0.6 + 0.4 * sin(t * 0.7 + beat) * sin(t * 0.31 + beat * 0.6);
	if (part > 0.65 && part < 0.85) {
		float loose = UV.x;
		float along = VERTEX.z + VERTEX.y * 0.6 + VERTEX.x;
		float wave = sin(along * 5.0 - t * 4.2 + beat) + 0.5 * sin(along * 9.0 - t * 6.8 + beat * 2.0);
		float amount = mix(0.03, 0.16, breeze * gust);
		vec3 out_dir = abs(NORMAL.x) > abs(NORMAL.z) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		VERTEX += out_dir * wave * amount * loose;
		VERTEX += out_dir * loose * loose * 0.35 * breeze * gust;
		vec3 along_dir = out_dir.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		NORMAL = normalize(NORMAL - sign(dot(NORMAL, out_dir)) * along_dir * cos(along * 5.0 - t * 4.2 + beat) * amount * 2.5 * min(loose * 2.0, 1.0));
	} else if (part > 0.4 && part < 0.6) {
		float a = t * mix(0.3, 5.0, breeze) + sin(t * 0.7 + beat) * 1.5 * breeze + beat;
		float c = cos(a);
		float s = sin(a);
		vec3 p = VERTEX - pivot;
		VERTEX = pivot + vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z);
		NORMAL = vec3(NORMAL.x * c - NORMAL.y * s, NORMAL.x * s + NORMAL.y * c, NORMAL.z);
	} else if (part < 0.35) {
		vec3 p = VERTEX - pivot;
		float swing = breeze * gust * 0.16;
		VERTEX.x += sin(t * 2.3 + beat) * swing * -p.y;
		VERTEX.z += sin(t * 1.9 + beat * 1.7) * swing * -p.y;
	}
}

void fragment() {
	vec3 albedo = to_linear(COLOR.rgb);
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	EMISSION = albedo * lift;
}
