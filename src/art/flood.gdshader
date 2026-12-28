shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// The lava that a slab pushes out as it goes down: it wells up from under the slab and runs over the tile in a few
// round tongues, one sooner and further than the other. The stone shows between them.
#include "res://src/art/magma.gdshaderinc"

// How far it has run: 0 is not out of the hole yet, 1 is as far as it gets.
uniform float spread = 0.0;

varying vec2 place;
varying vec2 on_tile;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	on_tile = VERTEX.xz;
}

void fragment() {
	// Between a circle and a square, as the hole is.
	vec2 squared = on_tile * on_tile;
	float far = sqrt(sqrt(dot(squared, squared)));
	// By its direction only, so that the tongues are round. Every tile has its own.
	vec2 seed = floor(place - on_tile + 0.5) * 3.7;
	float tongue = smoothstep(0.2, 0.8, blotches(on_tile / max(length(on_tile), 0.001) * 2.1 + seed + 9.0));
	float run = smoothstep(0.35 * (1.0 - tongue), 0.65 + 0.35 * (1.0 - tongue), spread);
	float edge = mix(0.27, 0.395 + 0.095 * tongue, run) - far;
	edge += 0.006 * sin(TIME * 1.1 + tongue * 8.0) * run;

	vec3 color = lava(place * 1.25);
	// Hottest where it comes out.
	color = mix(color, hot * vec3(1.06, 1.18, 1.3), 0.75 * smoothstep(0.415, 0.36, far + 0.03 * tongue));
	// A thick, round edge: it catches some light on top and is already cooling at its foot.
	color = mix(color, hot, 0.6 * smoothstep(0.045, 0.032, edge));
	color = mix(deep * 0.45, color, smoothstep(0.010, 0.026, edge));
	// Round it the stone glows.
	float inside = smoothstep(-0.003, 0.003, edge);
	float glow = smoothstep(-0.11, 0.0, edge);
	ALBEDO = mix(plain, color, inside);
	ALPHA = max(inside, 0.38 * glow * glow) * smoothstep(0.0, 0.05, spread) * step(max(abs(on_tile.x), abs(on_tile.y)), 0.499);
}
