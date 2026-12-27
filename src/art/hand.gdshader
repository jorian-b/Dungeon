shader_type spatial;
// The hand of the tutorials: a flat, see-through sign over the room, with no light or shadow on it,
// and a wrist that fades out. Its outline is hand_edge.gdshader. It writes its depth, so that no
// part of it shows through another and only the outline is left of what lies behind it.
render_mode unshaded, shadows_disabled, depth_draw_always;

uniform vec3 color : source_color = vec3(0.93, 0.88, 0.77);
uniform float strength = 1.0;
varying float back;

void vertex() {
	// How far towards the wrist it is on the screen, so that the fingers under the hand fade with it.
	vec2 arm = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xy;
	back = dot((MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).xy, arm) / dot(arm, arm);
}

void fragment() {
	ALBEDO = color;
	ALPHA = strength * 0.45 * (1.0 - smoothstep(0.03, 0.24, back));
}
