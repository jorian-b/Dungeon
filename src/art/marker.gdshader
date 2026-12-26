shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A rounded floor marking. Each meaning has its own pattern as well as its own colour.

uniform vec4 fill : source_color;
uniform vec4 edge : source_color;
uniform bool dashed;
uniform bool skull;
// Only the four corners of the edge: a frame round whoever stands there.
uniform bool corners;
// Half the thickness of the edge.
uniform float width = 0.045;
// How much the brightness goes up and down. The pattern and the colour stay as they are.
uniform float throb = 0.0;
instance uniform float strength = 1.0;
// How much of the fill is taken away. The edge and the skull stay.
instance uniform float see_through = 0.0;

float cover(float distance_to_shape) {
	float blur = max(fwidth(distance_to_shape), 0.0001);
	return 1.0 - smoothstep(-blur, blur, distance_to_shape);
}

float box(vec2 at, vec2 half_size) {
	vec2 away = abs(at) - half_size;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0);
}

// A round head with a jaw, minus the eyes, the nose and the gaps between the teeth.
float skull_shape(vec2 at) {
	vec2 side = vec2(abs(at.x), at.y);
	float bone = min(length((at - vec2(0.0, -0.08)) * vec2(0.92, 1.0)) - 0.3,
		box(at - vec2(0.0, 0.24), vec2(0.13, 0.1)) - 0.04);
	float eye = length(side - vec2(0.125, -0.04)) - 0.088;
	float nose = length(at - vec2(0.0, 0.11)) - 0.035;
	float gap = box(side - vec2(0.055, 0.33), vec2(0.014, 0.07));
	return max(bone, -min(min(eye, nose), gap));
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
		line = max(line, cover(skull_shape(at)));
	}
	vec4 color = mix(vec4(fill.rgb, fill.a * (1.0 - see_through)), edge, line);
	ALBEDO = color.rgb * (1.0 + throb * sin(TIME * 3.0));
	ALPHA = color.a * cover(outside) * strength;
}
