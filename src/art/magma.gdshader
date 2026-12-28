shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lava that lies still: see magma.gdshaderinc.
#include "res://src/art/magma.gdshaderinc"

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = lava(place);
}
