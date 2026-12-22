shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A rounded floor marking. Each meaning has its own pattern as well as its own colour.

uniform vec4 fill : source_color;
uniform vec4 edge : source_color;
uniform bool dashed;
uniform bool crossed;
// How much the brightness goes up and down. The pattern and the colour stay as they are.
uniform float throb = 0.0;
instance uniform float strength = 1.0;

float cover(float distance_to_shape) {
	float blur = max(fwidth(distance_to_shape), 0.0001);
	return 1.0 - smoothstep(-blur, blur, distance_to_shape);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	vec2 corner = abs(at) - vec2(0.7);
	float outside = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - 0.27;
	float line = cover(abs(outside + 0.05) - 0.045);
	if (dashed) {
		float along = abs(at.x) > abs(at.y) ? at.y : at.x;
		line *= cover(abs(fract(along * 2.2) - 0.5) - 0.28);
	}
	if (crossed) {
		vec2 turned = abs(vec2(at.x + at.y, at.x - at.y)) * 0.7071;
		float bar = max(max(turned.x, turned.y) - 0.27, min(turned.x, turned.y) - 0.055);
		line = max(line, cover(bar));
	}
	vec4 color = mix(fill, edge, line);
	ALBEDO = color.rgb * (1.0 + throb * sin(TIME * 3.0));
	ALPHA = color.a * cover(outside) * strength;
}
