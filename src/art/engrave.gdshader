shader_type canvas_item;
// Cuts what is red (gold laid in) or green (bare stone) in what is written into stone: a flat bottom,
// upright walls, and light from the top left.
render_mode blend_disabled, unshaded;

// In parts of a tile, and how many tiles the picture is.
uniform sampler2D written : filter_linear;
uniform float wall = 0.0053;
uniform vec2 drop = vec2(0.0056, 0.01);
uniform vec2 tiles = vec2(1.0);
const vec2 LIP = vec2(0.0034, 0.005);

float cut(vec2 at) {
	vec2 found = texture(written, at).rg;
	return max(found.r, found.g);
}

vec4 carve(vec2 at) {
	vec2 kind = texture(written, at).rg;
	float inside = max(kind.r, kind.g);
	bool gold = kind.r > kind.g;
	vec3 dark = vec3(0.063, 0.059, 0.157);
	vec3 bottom = gold ? vec3(0.890, 0.627, 0.227) : vec3(0.152, 0.148, 0.305);
	vec3 shade = gold ? vec3(0.659, 0.392, 0.110) : vec3(0.088, 0.084, 0.197);
	vec3 light = gold ? vec3(1.0, 0.863, 0.522) : vec3(0.753, 0.761, 0.933);
	vec3 color = mix(bottom, shade, 1.0 - cut(at - drop / tiles));
	vec2 outward = vec2(0.0);
	for (int i = 0; i < 24; i++) {
		vec2 way = vec2(cos(float(i) * TAU / 24.0), sin(float(i) * TAU / 24.0));
		outward += way * (1.0 - cut(at + way * wall / tiles));
	}
	float edge = smoothstep(0.3, 1.2, length(outward));
	color = mix(color, dot(outward, vec2(0.57, 0.82)) > 0.0 ? light : dark, edge);
	// Below a cut a thin edge of the stone catches the light.
	float lip = clamp(cut(at - LIP / tiles) - inside, 0.0, 1.0) * 0.6;
	color = mix(vec3(0.725, 0.733, 0.910), color, step(0.02, inside) * inside);
	return vec4(color, lip * (1.0 - inside) + inside);
}

void fragment() {
	// Four spots in each pixel, for smooth edges.
	vec3 color = vec3(0.0);
	float seen = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 spot = (vec2(float(i & 1), float(i >> 1)) - 0.5) * 0.5;
		vec4 found = carve(UV + spot * fwidth(UV));
		color += found.rgb * found.a;
		seen += found.a;
	}
	COLOR = seen < 0.04 ? vec4(0.0) : vec4(color / seen, seen / 4.0);
}
