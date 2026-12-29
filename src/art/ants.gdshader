shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
// A line of dashes that walk along it. UV.x counts the dashes along the line, UV.y goes across it from 0 to 1.

uniform vec4 color : source_color;
// Dashes a second.
uniform float pace = 1.6;
// How much of each step is dash.
uniform float full = 0.62;

void fragment() {
	float along = abs(fract(UV.x - TIME * pace) - 0.5);
	float across = abs(UV.y - 0.5);
	float soft = max(fwidth(UV.x), 0.001);
	float dash = 1.0 - smoothstep(full * 0.5 - soft, full * 0.5 + soft, along);
	float edge = max(fwidth(UV.y), 0.001);
	ALBEDO = color.rgb;
	ALPHA = color.a * dash * (1.0 - smoothstep(0.5 - edge, 0.5, across));
}
