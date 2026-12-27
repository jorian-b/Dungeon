shader_type spatial;
// What the finger of the tutorials leaves on the floor: a dot with a ring that spreads out from it,
// or the trail of a swipe. Walls that stand in front do not hide it, as with the rings of a sound,
// but characters do: they write MeshKit.IN_FRONT in the stencil.
render_mode unshaded, shadows_disabled, depth_test_disabled;
stencil_mode read, compare_not_equal, 1;

uniform bool trail = false;
// Only the soft shadow under the hand.
uniform bool shade = false;
uniform float strength = 0.0;
// How far the ring has spread: 0 and 1 are no ring.
uniform float wave = 0.0;

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float seen;
	if (trail) {
		seen = strength * (1.0 - UV.y) * smoothstep(0.5, 0.4, abs(UV.x - 0.5));
	} else {
		seen = strength * smoothstep(0.34, 0.31, away)
			+ (1.0 - wave) * step(0.001, wave) * smoothstep(0.07, 0.04, abs(away - 0.3 - 0.62 * wave));
	}
	ALBEDO = vec3(1.0, 0.56, 0.12);
	ALPHA = clamp(seen, 0.0, 1.0) * 0.9;
	if (shade) {
		ALBEDO = vec3(0.13, 0.12, 0.27);
		ALPHA = strength * smoothstep(1.0, 0.1, away);
	}
}
