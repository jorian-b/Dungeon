shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lava that flows, with darker scum drifting on it and bubbles that swell and burst. It goes by where it is in
// the room, so it runs on from one tile into the next.

uniform vec3 scum : source_color = vec3(0.55, 0.13, 0.07);
uniform vec3 deep : source_color = vec3(0.86, 0.24, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.47, 0.10);
uniform vec3 white_hot : source_color = vec3(1.0, 0.80, 0.36);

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
	// Slow swirls push the pattern about while all of it drifts one way.
	vec2 at = place * 4.2 + vec2(TIME * 0.13, TIME * 0.08);
	at += 0.35 * vec2(sin(at.y * 1.3 + TIME * 0.33), sin(at.x * 1.7 - TIME * 0.27));
	float wide = blotches(at);
	float heat = 0.62 * wide + 0.38 * blotches(at * 2.3 + vec2(7.0, TIME * 0.1));
	vec3 color = mix(scum, deep, smoothstep(0.34, 0.47, heat));
	color = mix(color, hot, smoothstep(0.46, 0.64, heat));
	color = mix(color, white_hot, 0.75 * smoothstep(0.62, 0.8, heat));

	// One bubble at a time in every patch, each time somewhere else.
	vec2 patch_at = place * 1.9;
	vec2 cell = floor(patch_at);
	float beat = TIME * 0.3 + scatter(cell).y * 9.0;
	float age = fract(beat);
	vec2 middle = 0.28 + 0.44 * scatter(cell + floor(beat) * 7.0);
	float size = 0.15 * smoothstep(0.0, 0.7, age);
	vec2 off = patch_at - cell - middle;
	float far = length(off);
	float shown = smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.86, age);
	float rim = smoothstep(0.045, 0.0, abs(far - size));
	float shine = smoothstep(0.05, 0.0, length(off + size * 0.35));
	color = mix(color, hot, shown * smoothstep(size, size - 0.03, far) * 0.7);
	color = mix(color, white_hot, shown * max(rim * 0.5, shine));
	ALBEDO = color;
}
