shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// A vent with lava in it: it smoulders, then the lava bubbles and shines through the cracks around it, and then it
// shoots up as a thick column, yellow at its foot and red at its top. How far its node is under the floor tells how much
// pressure is left: at `tall` under it the vent smoulders, halfway it bubbles, at the floor it erupts.
// What a corner is part of is in its blue: 0 the column, 0.3 a crack, 0.5 the lava in the vent, 0.7 a bubble and 1 a
// drop. Of the last two, red is their moment and green their way.

uniform vec3 dark : source_color = vec3(0.13, 0.07, 0.09);
uniform vec3 red : source_color = vec3(0.80, 0.21, 0.07);
uniform vec3 orange : source_color = vec3(0.95, 0.45, 0.11);
uniform vec3 yellow : source_color = vec3(1.0, 0.74, 0.32);
uniform float tall = 0.4;
// How high it shoots, how wide it is at its foot, and how high above the floor the lava lies in the vent.
uniform float high = 1.0;
uniform float wide = 0.2;
uniform float level = 0.1;
uniform float drop = 0.05;
uniform float bubble = 0.05;
// How far from the vent the drops fall.
uniform float spread = 0.45;

varying vec3 spot;
varying float kind;
varying float heat;
varying float age;

float scatter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float blotches(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part *= part * (3.0 - 2.0 * part);
	return mix(mix(scatter(cell), scatter(cell + vec2(1.0, 0.0)), part.x),
		mix(scatter(cell + vec2(0.0, 1.0)), scatter(cell + vec2(1.0, 1.0)), part.x), part.y);
}

// How far round something is, without a seam where the circle closes.
float round_of(vec2 at) {
	float angle = atan(at.x, at.y);
	return 2.3 * sin(angle + 0.7) + 1.4 * cos(2.0 * angle) + 0.6 * sin(3.0 * angle);
}

void vertex() {
	float under = MODEL_MATRIX[3].y;
	heat = clamp(1.0 + under / tall, 0.0, 1.0);
	float pressure = smoothstep(0.6, 1.0, heat);
	kind = COLOR.b;
	spot = VERTEX;
	float gone = 0.0;
	if (kind < 0.08) {
		// Its sides are never quite still, the less so the higher.
		float up = VERTEX.y / high;
		VERTEX.xz *= 1.0 + (blotches(vec2(round_of(VERTEX.xz) * 1.6, up * 4.0 - TIME * 6.0)) - 0.5) * mix(0.1, 0.45, up);
		VERTEX.y *= pressure;
		VERTEX.xz *= mix(0.6, 1.0, pressure);
		VERTEX.y += level;
		gone = step(pressure, 0.02);
	} else if (kind > 0.6 && kind < 0.8) {
		float beat = TIME * 1.3 + COLOR.r;
		age = fract(beat);
		float lot = COLOR.g * TAU + floor(beat) * 2.4;
		float size = smoothstep(0.0, 0.8, age) * mix(0.55, 1.0, COLOR.g) * smoothstep(0.42, 0.51, heat);
		VERTEX -= NORMAL * bubble * (1.0 - size);
		VERTEX.xz += vec2(cos(lot), sin(lot)) * wide * 0.75 * sqrt(fract(lot * 3.1));
		gone = step(size, 0.02) + step(0.05, pressure);
	} else if (kind > 0.8) {
		float beat = TIME * (0.9 + 0.5 * COLOR.g) + COLOR.r;
		age = fract(beat);
		float throw = floor(beat);
		float angle = COLOR.g * TAU + throw * 2.4;
		float lot = fract(COLOR.r * 7.0 + throw * 0.618);
		float size = mix(1.0, 0.35, fract(lot * 5.0)) * (1.0 - 0.4 * age) * pressure;
		// A round head with a tail behind it, along the way it goes.
		vec3 going = normalize(vec3(cos(angle) * 0.5, 1.7 * (1.0 - 2.0 * age), sin(angle) * 0.5));
		float behind = max(0.0, -dot(NORMAL, going));
		VERTEX -= NORMAL * drop * (1.0 - size * (1.0 - 0.6 * behind));
		VERTEX -= going * behind * drop * size * 2.2;
		VERTEX.y += level + high * (0.45 + 3.2 * age * (1.0 - age) * mix(0.5, 1.0, lot) - 0.45 * age) * pressure;
		VERTEX.xz += vec2(cos(angle), sin(angle)) * (wide + spread * age * mix(1.0, 0.5, lot));
		gone = step(pressure, 0.02);
	}
	VERTEX.y -= under + step(0.5, gone);
}

void fragment() {
	vec3 color;
	if (kind < 0.08) {
		float up = spot.y / high;
		float around = round_of(spot.xz);
		// Its top is torn into a few broad tongues, whole ones: no holes and no loose threads.
		if (up > 0.66 + 0.34 * blotches(vec2(around * 1.5, TIME * 3.5))) {
			discard;
		}
		// Long streaks that race up it.
		float streak = blotches(vec2(around * 2.4, up * 3.5 - TIME * 6.0));
		float hot = 1.08 - up * 1.05 + (streak - 0.5) * 0.65;
		// What you see of its inside behind the tongues is part of its top.
		hot = FRONT_FACING ? hot : 0.0;
		color = mix(red, orange, smoothstep(0.38, 0.42, hot));
		color = mix(color, yellow, smoothstep(0.76, 0.80, hot));
	} else if (kind < 0.4) {
		// Dark until the lava rises in it, from the vent outwards.
		float shine = smoothstep(0.0, 0.25, heat * 1.7 - 0.15 - length(spot.xz));
		color = mix(dark * 0.5, mix(red, orange, smoothstep(0.55, 0.2, length(spot.xz))), shine);
	} else if (kind < 0.6) {
		// A dark skin with a glow in its cracks. As it heats up the cracks widen, until the last pieces of skin melt.
		vec2 at = spot.xz * 9.0;
		float crack = abs(blotches(at) - 0.5) + 0.5 * abs(blotches(at * 1.9 + 4.0) - 0.5);
		float open = 0.10 + 0.30 * smoothstep(0.0, 0.36, heat) + 0.5 * smoothstep(0.34, 0.46, heat);
		float hot = smoothstep(0.10, 0.50, heat);
		float melt = blotches(spot.xz * 6.0 + vec2(TIME * 0.4, TIME * 0.25)) - 0.5 * (1.0 - hot);
		vec3 lava = mix(red * (0.6 + 0.4 * hot), orange, smoothstep(0.24, 0.30, melt));
		lava = mix(lava, yellow, smoothstep(0.60, 0.66, melt + heat * 0.15));
		// A red edge along what is left of the skin.
		vec3 skin = mix(red * 0.55, dark, smoothstep(open + 0.01, open + 0.06, crack));
		color = mix(lava, skin, smoothstep(open - 0.02, open + 0.01, crack));
	} else if (kind < 0.8) {
		// A light spot on the side of the torches.
		float side = dot(normalize(NORMAL), normalize(vec3(-0.25, 0.55, 0.8)));
		color = mix(red, orange, smoothstep(0.42, 0.48, side));
		color = mix(color, yellow, smoothstep(0.88, 0.91, side));
	} else {
		color = mix(orange, red, smoothstep(0.35, 0.42, age));
	}
	ALBEDO = color;
}
