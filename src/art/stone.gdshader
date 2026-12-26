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
