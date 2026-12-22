shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// Draws nothing you can see, but claims its place in the depth. A see-through model is drawn
// with this first and with its colours after, so only its nearest surface gets coloured. Without
// it the parts of the model show through each other, in whatever order they happen to be drawn.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
