shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lava that flows: one orange, with a few large, plain shapes drifting on it and now and then a bubble. As calm as the
// rest of the game, and not so hot that it is yellow: the signs on the floor have to stand out more. It goes by where it is in the room, so it runs on from one tile into the next.

uniform vec3 deep : source_color = vec3(0.62, 0.17, 0.07);
uniform vec3 plain : source_color = vec3(0.76, 0.26, 0.08);
uniform vec3 hot : source_color = vec3(0.89, 0.41, 0.13);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 scatter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// Soft blotches, from 0 to 1.
float blotches(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part *= part * (3.0 - 2.0 * part);
	return mix(mix(scatter(cell).x, scatter(cell + vec2(1.0, 0.0)).x, part.x),
		mix(scatter(cell + vec2(0.0, 1.0)).x, scatter(cell + vec2(1.0, 1.0)).x, part.x), part.y);
}

void fragment() {
	// Slow swirls push the shapes about while all of them drift one way.
	vec2 at = place * 2.7 + vec2(TIME * 0.09, TIME * 0.05);
	at += 0.3 * vec2(sin(at.y * 1.3 + TIME * 0.27), sin(at.x * 1.7 - TIME * 0.21));
	float heat = blotches(at);
	vec3 color = mix(deep, plain, smoothstep(0.30, 0.35, heat));
	color = mix(color, hot, smoothstep(0.66, 0.71, heat));

	// One bubble at a time in every patch, each time somewhere else.
	vec2 patch_at = place * 1.3;
	vec2 cell = floor(patch_at);
	float beat = TIME * 0.3 + scatter(cell).y * 9.0;
	float age = fract(beat);
	vec2 middle = 0.28 + 0.44 * scatter(cell + floor(beat) * 7.0);
	float size = 0.11 * smoothstep(0.0, 0.7, age);
	vec2 off = patch_at - cell - middle;
	float far = length(off);
	float shown = smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.86, age);
	color = mix(color, hot, shown * smoothstep(size, size - 0.02, far));
	ALBEDO = color;
}
