// Draws nothing. Every vertex is sent off screen and any pixel left over is
// thrown away, so no triangles show and no shadows are cast. The Season node
// puts this on tree leaves in winter (see scripts/season.gd) so the trees
// look bare.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	POSITION = vec4(0.0, 0.0, -10.0, 1.0);
}

void fragment() {
	discard;
}
