shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// The stone of a room. It looks like everything else that is built in code: the colours are in
// the mesh, and it is matt. It is lit at every pixel, not at the corners: pieces of one wall lie
// in each other with their corners in different places, and a torch would show where. On top
// of that the walls are a little lighter in one
// place and darker in the next, a little warmer here and cooler there, by where they stand.
// So a long wall is not one flat colour, and still has no seams. The floor stays as it is.

// Where the patches lie. Each room has its own.
uniform vec2 shift = vec2(0.0);
// How much lighter or darker, and how much warmer or cooler, at most.
uniform float light = 0.07;
uniform float warmth = 0.035;
// The front wall: from which z it stands and how far to either side, and between which heights
// it fades out, from whole to gone. It fades in a pattern of dots and is not see-through, so
// that nothing has to be sorted.
uniform vec2 front = vec2(1000.0, 0.0);
uniform vec2 front_fade = vec2(1000.0, 1001.0);
// The walls inside the room fade the same way, so that what stands behind them shows: from
// which z they stand, in front of the back wall, and how far to either side.
uniform vec2 inside = vec2(1000.0, 0.0);

varying vec3 place;

void vertex() {
	// As the standard material does for colours stored the way the screen shows them.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92),
			lessThan(COLOR.rgb, vec3(0.04045)));
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 fades = place.z > front.x ? front : inside;
	if (place.z > fades.x && abs(place.x) < fades.y && place.y > front_fade.x) {
		float there = 1.0 - smoothstep(front_fade.x, front_fade.y, place.y);
		ivec2 dot = ivec2(FRAGCOORD.xy) % 4;
		const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if (there < (BAYER[dot.y * 4 + dot.x] + 0.5) / 16.0) {
			discard;
		}
	}
	vec2 at = place.xz + shift;
	// Wide patches with smaller ones in them.
	float patches = 0.65 * sin(at.x * 1.7 + at.y * 0.9) * sin(at.y * 1.9 - at.x * 0.6 + 4.1)
		+ 0.35 * sin(at.x * 4.3 - at.y * 3.1) * sin(at.y * 4.9 + at.x * 2.2 + 2.0);
	float tint = sin(at.x * 1.1 - at.y * 1.6 + 0.7) * sin(at.y * 1.3 + at.x * 0.8 + 2.9);
	// Only what stands up from the floor.
	float wall = smoothstep(0.2, 0.34, place.y);
	vec3 color = COLOR.rgb * (1.0 + light * patches * wall);
	color.r *= 1.0 + warmth * tint * wall;
	color.b *= 1.0 - warmth * tint * wall;
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
