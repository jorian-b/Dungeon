shader_type canvas_item;
render_mode unshaded, blend_disabled;
// What fire has done to the stone of a room, seen from above: soot, scorch, and where the joints glow. It is drawn
// once, when the room is built, and stone.gdshader looks it up: working it out at every pixel of every frame took a
// phone more than twice as long as all the rest of the picture.
//
// The colours are how much darker the stone gets, so that nothing at all means clean stone. The alpha is how much
// the joints glow. See DungeonArt.fire_at, which has to say the same.

// As in stone.gdshader.
uniform vec2 shift = vec2(0.0);
uniform vec2 room = vec2(1.0);
uniform float fire = 0.0;
// Which tiles have lava under them, see DungeonArt._lava_map. Between two tiles it runs from one into the other.
uniform sampler2D lava : hint_default_black, filter_linear, repeat_disable;

float scatter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Soft blotches, from 0 to 1.
float blotches(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part *= part * (3.0 - 2.0 * part);
	return mix(mix(scatter(cell), scatter(cell + vec2(1.0, 0.0)), part.x),
		mix(scatter(cell + vec2(0.0, 1.0)), scatter(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	vec2 place = (UV * 2.0 - 1.0) * room;
	vec2 at = place + shift;
	// Wide patches with smaller ones in them.
	float patches = 0.65 * sin(at.x * 1.7 + at.y * 0.9) * sin(at.y * 1.9 - at.x * 0.6 + 4.1)
		+ 0.35 * sin(at.x * 4.3 - at.y * 3.1) * sin(at.y * 4.9 + at.x * 2.2 + 2.0);
	float edge = mix(0.5, -0.25, fire);
	float burning = smoothstep(edge, edge + 0.6, patches) * (0.4 + 0.55 * fire);
	// Where it burns the most there is no soot but scorch, see below.
	float scorched = smoothstep(0.7, 1.0, fire);

	// Soot, in wisps along its rim.
	float wisps = 0.13 * sin(at.x * 9.1 + 2.0 * sin(at.y * 4.3)) * sin(at.y * 10.3 + 2.0 * sin(at.x * 5.1));
	float soot = smoothstep(edge - 0.2, edge + 0.75, patches + wisps);
	// Thin soot is a brown haze. Where it lies thicker it is darker, and grey. All of it stays light.
	// That changes slowly from place to place, or the wisps would turn into stripes.
	float thick = smoothstep(0.25, 0.9, soot)
		* smoothstep(-0.35, 0.75, sin(at.x * 2.1 + 0.9 * sin(at.y * 1.7)) * sin(at.y * 2.5 + 0.8 * sin(at.x * 1.3) + 0.8) + 0.7 * wisps);
	vec3 color = mix(vec3(1.0), mix(vec3(0.92, 0.79, 0.68), vec3(0.60, 0.58, 0.64), thick), soot * (0.45 + 0.55 * fire) * (1.0 - scorched));

	// Tiles are burnt from the joints that glow: darkest at the edge, fading towards the middle, and coming apart in
	// specks where it ends.
	vec2 on_tile = abs(fract(place + room - 0.1) - 0.5);
	vec2 off_edge = max(0.48 - on_tile, 0.0);
	// Two edges that meet burn the corner between them further in.
	float in_from_edge = off_edge.x * off_edge.y / (off_edge.x + off_edge.y + 0.02) * 1.5;
	float reach = 0.37 * smoothstep(edge, edge + 0.95, patches);
	float ragged = blotches(at * 5.0) - 0.5;
	float grain = blotches(at * 31.0) - 0.5;
	// The fade is as long everywhere, so a lighter burn is paler too, not only narrower.
	float burnt = clamp((reach - in_from_edge - 0.09 * ragged) / 0.46, 0.0, 1.0) * smoothstep(0.0, 0.1, reach);
	// Next to lava a tile is burnt in any case, from the side of the lava.
	vec2 on_map = (place + room - 0.1) / (2.0 * room - 0.2);
	float to_lava = 0.5 - texture(lava, on_map).r;
	float by_lava = clamp((0.50 - to_lava - 0.24 * ragged) / 0.42, 0.0, 1.0) * smoothstep(0.5, 0.36, to_lava);
	burnt = max(burnt, by_lava);
	burnt = clamp(burnt + 0.22 * grain * smoothstep(0.0, 0.25, burnt) * smoothstep(1.0, 0.5, burnt), 0.0, 1.0);
	color *= mix(vec3(1.0), mix(vec3(0.80, 0.71, 0.64), vec3(0.44, 0.39, 0.38) - 0.08 * by_lava, smoothstep(0.25, 0.95, burnt)),
		smoothstep(0.0, 0.6, burnt) * scorched);

	// Crust has only a hint of it, all over.
	if (texelFetch(lava, ivec2(floor(on_map * vec2(textureSize(lava, 0)))), 0).r > 0.5) {
		float charred = blotches(at * 3.1 + 7.0) * 0.7 + blotches(at * 7.7) * 0.3;
		color = mix(vec3(1.0), vec3(0.81, 0.79, 0.785), smoothstep(0.22, 0.82, charred + 0.10 * (blotches(at * 34.0) - 0.5)));
	}
	COLOR = vec4(1.0 - color, burning);
}
