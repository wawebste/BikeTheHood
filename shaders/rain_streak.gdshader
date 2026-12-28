// Falling raindrops, drawn as thin upright streaks that turn to the camera.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.8, 0.87, 0.95, 0.42);
// Darker at night (0-1).
uniform float light = 1.0;

varying float near;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 p = at + side * VERTEX.x + vec3(0.04, 1.0, 0.02) * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	near = smoothstep(1.2, 3.5, length(to_cam));  // no big smears right at the camera
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = color.rgb * light;
	ALPHA = color.a * near * (1.0 - abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
}
