shader_type spatial;
// The outline of the hand of the tutorials: the inside of a slightly larger hand, which shows only
// around the hand itself. It is as thick everywhere, whatever way the skin faces.
render_mode unshaded, shadows_disabled, cull_front, depth_draw_always;

uniform vec3 color : source_color = vec3(0.93, 0.88, 0.77);
uniform float strength = 1.0;
// How thick it is, in parts of a tile.
uniform float width = 0.017;
varying float back;

void vertex() {
	// How far towards the wrist it is on the screen, so that the fingers under the hand fade with it.
	vec2 arm = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xy;
	back = dot((MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).xy, arm) / dot(arm, arm);
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 out_way = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	at.xy += out_way.xy / max(length(out_way.xy), 0.001) * width;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	ALBEDO = color;
	ALPHA = strength * (1.0 - smoothstep(0.03, 0.2, back));
}
