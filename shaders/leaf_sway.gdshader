// Tree leaves that sway gently in the wind.
//
// The Season node puts this on every tree's leaf materials (see
// scripts/season.gd), with the same flat color the model had. Nothing is
// saved into the models or the props/ scenes.
//
// The higher a leaf clump is above the tree's base, the further it moves,
// so trunks stay put and the canopy rocks. Each tree gets its own timing
// from where it stands, so the street doesn't move in lockstep.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform float metallic = 0.0;
// How far the top of a 10 m tree moves, in meters.
uniform float sway = 0.12;
// Little quick flutter on top of the slow sway.
uniform float flutter = 0.025;

void vertex() {
	float h = clamp((VERTEX.y - 2.0) / 8.0, 0.0, 1.5);
	vec3 tree = NODE_POSITION_WORLD;
	float phase = tree.x * 0.37 + tree.z * 0.23;
	float slow = sin(TIME * 0.9 + phase) + 0.35 * sin(TIME * 2.1 + phase * 1.7);
	float side = cos(TIME * 0.7 + phase * 1.3);
	// Flutter differs from clump to clump (and leaf to leaf)
	float f = sin(TIME * 4.3 + dot(VERTEX, vec3(2.1, 1.7, 2.9)));
	VERTEX.x += (slow * sway + f * flutter) * h;
	VERTEX.z += (side * sway * 0.5 + f * flutter) * h;
	VERTEX.y += f * flutter * 0.5 * h;
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
