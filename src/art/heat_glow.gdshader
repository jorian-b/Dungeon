shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// The light that a tile of lava throws on the floor around it, on a flat square of two tiles wide.

uniform vec3 color : source_color = vec3(1.0, 0.36, 0.08);
uniform float strength = 1.0;

void fragment() {
	// Full over the tile itself, gone half a tile past its edge.
	vec2 out_of_tile = max(abs(UV - 0.5) * 2.0 - 0.5, 0.0) * 2.0;
	float near = max(0.0, 1.0 - length(out_of_tile));
	// The crust itself stays dark, or its cracks would not stand out.
	near *= mix(0.3, 1.0, smoothstep(-0.02, 0.02, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) - 0.25));
	ALBEDO = color;
	ALPHA = near * near * strength * (0.9 + 0.1 * sin(TIME * 1.9));
}
