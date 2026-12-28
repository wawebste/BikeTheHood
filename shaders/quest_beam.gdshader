// The soft column of light over the place to ride to (QuestSpot): bright at
// the bottom, fading out toward the top and at the edges.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.56, 0.12);
uniform float strength = 0.6;

void fragment() {
	float up = pow(clamp(UV.y * 2.0, 0.0, 1.0), 1.6);  // UV.y is 0.5 at the bottom of a cylinder's side
	float side = abs(dot(NORMAL, VIEW));
	ALBEDO = color;
	ALPHA = up * pow(side, 1.5) * strength * (0.9 + 0.1 * sin(TIME * 3.0));
}
