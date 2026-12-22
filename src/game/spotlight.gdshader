shader_type canvas_item;
// Darkens everything except a few lit spots. Each spot is a line with a radius, so it can be
// round or stretched.

uniform vec2 size = vec2(1080.0, 1920.0);
uniform float dark = 0.0;
uniform int count = 0;
uniform vec4 lines[4];
uniform float radii[4];

void fragment() {
	vec2 at = UV * size;
	float shade = 1.0;
	for (int i = 0; i < count; i++) {
		vec2 from = lines[i].xy;
		vec2 along = lines[i].zw - from;
		float part = clamp(dot(at - from, along) / max(dot(along, along), 0.001), 0.0, 1.0);
		float away = distance(at, from + along * part);
		shade *= smoothstep(radii[i], radii[i] + 70.0, away);
	}
	COLOR = vec4(0.03, 0.03, 0.08, dark * shade);
}
