shader_type spatial;
render_mode unshaded, shadows_disabled;
// The stone of a room. It looks like everything else that is built in code: the colours are in
// the mesh, and it is matt. It is lit at every pixel, not at the corners: pieces of one wall lie
// in each other with their corners in different places, and a torch would show where. On top
// of that the walls are a little lighter in one
// place and darker in the next, a little warmer here and cooler there, by where they stand.
// So a long wall is not one flat colour, and still has no seams. The floor stays as it is.
//
// It works out the light itself, as the engine would. Stone fills the screen, and on a phone the
// engine's own light at every pixel took half of the time there is for a frame. For the same reason
// nothing here may use discard.

// Where the patches lie. Each room has its own.
uniform vec2 shift = vec2(0.0);
// How much lighter or darker, and how much warmer or cooler, at most.
uniform float light = 0.07;
uniform float warmth = 0.035;
// The light from everywhere and the sun, as in the main scene: the way to it and its colour.
uniform vec3 ambient = vec3(0.6);
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 sun = vec3(0.0);
// Torches and lanterns, kept up to date by StoneLight: where each is with one over the square of
// its reach, and its colour.
uniform int lamps = 0;
uniform vec4 lamp_at[12];
uniform vec3 lamp_color[12];
// What the heat of the floor does to the colour of all stone.
uniform vec3 heat = vec3(1.0);
// How hot the floor is, from 0 to 1. Fire shines up through the joints between the tiles, more of it in one
// place than in the next, with soot around it. See DungeonArt.fire_at, which has to say the same.
uniform float fire = 0.0;
// Half the size of the room: outside it there is no fire.
uniform vec2 room = vec2(100.0);
// A colour in the mesh with an alpha under 1 glows by itself: at 0 it takes no light at all.
// Set to 0 where the alpha means something else.
uniform float glowing = 1.0;

varying vec3 place;
varying vec3 up;
varying vec3 base;

void vertex() {
	// As the standard material does for colours stored the way the screen shows them.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92),
			lessThan(COLOR.rgb, vec3(0.04045)));
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// All light wraps round: what faces away from it is not black.
	base = ambient + sun * (dot(up, sun_way) + 1.0) * 0.25;
}

void fragment() {
	vec3 color = COLOR.rgb;
	vec2 at = place.xz + shift;
	float patches = 0.0;
	if (place.y > 0.2 || fire > 0.0) {
		// Wide patches with smaller ones in them.
		patches = 0.65 * sin(at.x * 1.7 + at.y * 0.9) * sin(at.y * 1.9 - at.x * 0.6 + 4.1)
			+ 0.35 * sin(at.x * 4.3 - at.y * 3.1) * sin(at.y * 4.9 + at.x * 2.2 + 2.0);
	}
	// Only what stands up from the floor.
	if (place.y > 0.2) {
		float tint = sin(at.x * 1.1 - at.y * 1.6 + 0.7) * sin(at.y * 1.3 + at.x * 0.8 + 2.9);
		float wall = smoothstep(0.2, 0.34, place.y);
		color *= 1.0 + light * patches * wall;
		color.r *= 1.0 + warmth * tint * wall;
		color.b *= 1.0 - warmth * tint * wall;
	}
	vec3 lit = base;
	float burning = 0.0;
	float flicker = 1.0;
	if (fire > 0.0) {
		float edge = mix(0.5, -0.25, fire);
		burning = smoothstep(edge, edge + 0.6, patches) * (0.4 + 0.55 * fire);
		float inside = step(abs(place.x), room.x) * step(abs(place.z), room.y);
		burning *= inside;
		flicker = 0.88 + 0.12 * sin(TIME * 1.3 + at.x * 2.1 + at.y * 1.7);
		// Soot, in wisps along its rim, and only low on the walls.
		float wisps = 0.13 * sin(at.x * 9.1 + 2.0 * sin(at.y * 4.3)) * sin(at.y * 10.3 + 2.0 * sin(at.x * 5.1));
		float soot = smoothstep(edge - 0.45, edge + 0.55, patches + wisps);
		float low = smoothstep(0.75, 0.1, place.y) * inside;
		// Only pale stone changes colour: crust stays as dark and even as it is.
		float pale = low * smoothstep(0.32, 0.5, COLOR.g);
		// The stone itself was baked: rusty in one place, ashen and cooler in the next.
		float baked = sin(at.x * 1.5 - at.y * 0.8 + 1.3) * sin(at.y * 1.7 + at.x * 0.5 + 0.4) + 0.8 * wisps;
		color *= mix(vec3(1.0), baked > 0.0 ? vec3(1.12, 0.94, 0.80) : vec3(0.90, 0.95, 1.04),
			smoothstep(0.0, 0.9, abs(baked)) * (0.4 + 0.6 * fire) * pale);
		color *= 1.0 - 0.3 * soot * (0.45 + 0.55 * fire) * low;
		// Where it burnt longest the soot is darkest: a few spots that thin out softly.
		float spots = sin(at.x * 2.9 + 1.1 * sin(at.y * 1.9)) * sin(at.y * 3.2 + 1.1 * sin(at.x * 2.1) + 0.8) + 1.2 * wisps;
		color *= 1.0 - vec3(0.54, 0.57, 0.58) * smoothstep(0.25, 1.1, spots) * smoothstep(0.1, 0.8, soot)
			* (0.7 + 0.3 * fire) * pale;
		// It lights the foot of the walls and the rims of the tiles from below.
		float side = 1.0 - abs(normalize(up).y);
		lit += vec3(1.0, 0.26, 0.06) * (burning * flicker * 1.5 * side * smoothstep(0.4, -0.05, place.y));
		burning *= smoothstep(-0.02, -0.11, place.y);
	}
	float glow = (1.0 - COLOR.a) * glowing;
	// Embers breathe, each at its own moment.
	vec3 ember = COLOR.rgb * (0.86 + 0.14 * sin(TIME * 1.6 + place.x * 2.3 + place.z * 1.7 + place.y * 3.0));
	vec3 normal = normalize(up);
	for (int i = 0; i < lamps; i++) {
		vec3 way = lamp_at[i].xyz - place;
		float square = dot(way, way);
		float near = square * lamp_at[i].w;
		if (near >= 1.0) {
			continue;
		}
		near = 1.0 - near * near;
		float closeness = inversesqrt(square + 0.0001);
		lit += lamp_color[i] * (near * near * closeness * (dot(normal, way) * closeness + 1.0) * 0.25);
	}
	lit *= heat;
	if (OUTPUT_IS_SRGB) {
		// Colours are as the screen shows them here, and light has to be counted as it really is.
		color *= color * (color * 0.305306011 + 0.682171111) + 0.012522878;
		ALBEDO = max(1.055 * pow(color * lit, vec3(0.416666667)) - 0.055, vec3(0.0));
	} else {
		ALBEDO = color * lit;
	}
	ALBEDO = mix(ALBEDO, ember, glow);
	ALBEDO = mix(ALBEDO, mix(vec3(0.85, 0.2, 0.06), vec3(1.0, 0.58, 0.18), burning) * flicker, burning);
}
