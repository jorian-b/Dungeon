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
// Lighter or darker, and warmer or cooler: see tools/make_stone_patches.gd.
uniform sampler2D wall_patches : filter_linear, repeat_enable;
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
// place than in the next, with soot or scorch around it. Where, is in a picture: see scorch.gdshader.
uniform float fire = 0.0;
uniform sampler2D burns : hint_default_transparent, filter_linear, repeat_disable;
// Half the size of the room: outside it there is no fire.
uniform vec2 room = vec2(100.0);
// A colour in the mesh with an alpha under 1 glows by itself: at 0 it takes no light at all.
// Set to 0 where the alpha means something else.
uniform float glowing = 1.0;

varying vec3 place;
varying vec3 up;
varying vec3 base;
// How bright the fire (x) and the embers (y) are at this moment: they breathe, each at its own. Then how much of the
// scorch lies here, and how much this faces sideways. What can be worked out at the corners is not done at every pixel.
varying vec4 burn;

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
	burn = vec4(0.88 + 0.12 * sin(TIME * 1.3 + (place.x + shift.x) * 2.1 + (place.z + shift.y) * 1.7),
		0.86 + 0.14 * sin(TIME * 1.6 + place.x * 2.3 + place.z * 1.7 + place.y * 3.0),
		step(0.5, up.y) * step(place.y, 0.02), 1.0 - abs(up.y));
}

void fragment() {
	vec3 color = COLOR.rgb;
	// Only what stands up from the floor.
	if (place.y > 0.2) {
		// The picture is 12 tiles wide, and repeats.
		vec2 patches = texture(wall_patches, (place.xz + shift) / 12.0).rg * 2.0 - 1.0;
		float wall = smoothstep(0.2, 0.34, place.y);
		color *= 1.0 + light * patches.r * wall;
		color.r *= 1.0 + warmth * patches.g * wall;
		color.b *= 1.0 - warmth * patches.g * wall;
	}
	vec3 lit = base;
	float burning = 0.0;
	// Fire does not reach higher up the walls than this, nor outside the room.
	if (fire > 0.0 && place.y < 0.75 && abs(place.x) < room.x && abs(place.z) < room.y) {
		vec4 burnt = texture(burns, place.xz / room * 0.5 + 0.5);
		// Soot gets a bit up the walls. Scorch, on the hottest floors, only lies on top of the tiles.
		color *= 1.0 - burnt.rgb * (fire > 0.85 ? burn.z : min(1.0, 1.15 - 1.54 * place.y));
		// It lights the foot of the walls and the rims of the tiles from below.
		lit += vec3(1.0, 0.26, 0.06) * (burnt.a * burn.x * 1.1 * burn.w * burn.w * clamp(0.89 - 2.2 * place.y, 0.0, 1.0));
		burning = burnt.a * clamp(-0.22 - 11.1 * place.y, 0.0, 1.0);
	}
	float glow = (1.0 - COLOR.a) * glowing;
	vec3 ember = COLOR.rgb * burn.y;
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
	ALBEDO = mix(ALBEDO, mix(vec3(0.70, 0.16, 0.05), vec3(0.90, 0.41, 0.12), burning) * burn.x, burning);
}
