shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lava that a slab pushes out as it goes down: it wells up round the slab and runs over the rest of the tile.
#include "res://src/art/magma.gdshaderinc"

// How far it has run: 0 is not out of the hole yet, 1 is all over the tile.
uniform float spread = 0.0;

varying vec2 place;
varying vec2 on_tile;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	on_tile = VERTEX.xz;
}

void fragment() {
	// It runs further here than there, and stays off the tiles around it.
	float far = max(abs(on_tile.x), abs(on_tile.y)) + 0.10 * (blotches(place * 7.0) - 0.5) * (1.3 - spread);
	float edge = mix(0.24, 0.485, spread) - far;
	if (edge < 0.0 || spread <= 0.0) {
		discard;
	}
	// Its edge is already cooling.
	ALBEDO = mix(deep * 0.6, lava(place), smoothstep(0.008, 0.03, edge));
}
