shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A rounded floor marking. Each meaning has its own pattern as well as its own colour.

uniform vec4 fill : source_color;
uniform vec4 edge : source_color;
uniform bool dashed;
uniform bool skull;
// The same skull as everywhere else in the game.
uniform sampler2D skull_picture : filter_linear_mipmap, repeat_disable;
// Only the four corners of the edge: a frame round whoever stands there.
uniform bool corners;
// Half the thickness of the edge.
uniform float width = 0.045;
// How much the brightness goes up and down. The pattern and the colour stay as they are.
uniform float throb = 0.0;
instance uniform float strength = 1.0;
// How dark a band lies under the edge, for floor that is as bright as the edge itself.
instance uniform float backing = 0.0;
// How far the middle is left clear, to show the pressure plate it lies on. The edge and the skull stay.
instance uniform float window = 0.0;

float cover(float distance_to_shape) {
	float blur = max(fwidth(distance_to_shape), 0.0001);
	return 1.0 - smoothstep(-blur, blur, distance_to_shape);
}

float box(vec2 at, vec2 half_size) {
	vec2 away = abs(at) - half_size;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	vec2 corner = abs(at) - vec2(0.7);
	float outside = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - 0.27;
	float line = cover(abs(outside + width + 0.005) - width);
	if (corners) {
		line *= cover(0.5 - min(abs(at.x), abs(at.y)));
	}
	if (dashed) {
		float along = abs(at.x) > abs(at.y) ? at.y : at.x;
		line *= cover(abs(fract(along * 2.2) - 0.5) - 0.28);
	}
	if (skull) {
		line = max(line, texture(skull_picture, clamp(at + 0.5, 0.0, 1.0)).a);
	}
	float inside = cover(box(at, vec2(0.74))) * window;
	float band = cover(abs(outside + width + 0.005) - width * 2.2) * backing;
	vec4 ground = vec4(fill.rgb, mix(fill.a, fill.a * 0.3, inside));
	vec4 color = mix(mix(ground, vec4(0.03, 0.01, 0.015, 1.0), band), edge, line);
	ALBEDO = color.rgb * (1.0 + throb * sin(TIME * 3.0));
	ALPHA = color.a * cover(outside) * strength;
}
