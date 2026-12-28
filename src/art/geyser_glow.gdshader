shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
// The light of a geyser on the floor around it, as strong as the geyser is.

uniform vec3 color : source_color = vec3(0.95, 0.42, 0.12);
uniform float tall = 0.4;
varying float strength;

void vertex() {
	float under = MODEL_MATRIX[3].y;
	strength = smoothstep(0.35, 1.0, clamp(1.0 + under / tall, 0.0, 1.0)) * (0.9 + 0.1 * sin(TIME * 13.0));
	VERTEX.y += 0.03 - under;
}

void fragment() {
	float far = length(UV - 0.5) * 2.0;
	ALBEDO = color;
	ALPHA = 0.5 * strength * pow(clamp(1.0 - far, 0.0, 1.0), 1.6);
}
