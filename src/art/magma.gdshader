shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lava that flows. It goes by where it is in the room, so it runs on from one tile into the next.

uniform vec3 deep : source_color = vec3(0.72, 0.13, 0.03);
uniform vec3 hot : source_color = vec3(1.0, 0.42, 0.06);
uniform vec3 white_hot : source_color = vec3(1.0, 0.86, 0.36);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Slow swirls push the pattern about while all of it drifts one way.
	vec2 at = place * 3.4 + vec2(TIME * 0.16, TIME * 0.09);
	at += 0.55 * vec2(sin(at.y * 1.3 + TIME * 0.33), sin(at.x * 1.7 - TIME * 0.27));
	at += 0.3 * vec2(sin(at.y * 2.9 - TIME * 0.41), sin(at.x * 2.3 + TIME * 0.37));
	float pools = 0.5 + 0.5 * sin(at.x * 1.4 + 0.6 * sin(at.y)) * sin(at.y * 1.6 + 1.0);
	// Bright veins where two streams meet.
	float vein = 1.0 - abs(sin(at.x * 1.1 + at.y * 0.8 + 1.2 * sin(at.y * 0.9)));
	vein *= vein;
	vec3 color = mix(deep, hot, smoothstep(0.15, 0.7, pools));
	ALBEDO = mix(color, white_hot, smoothstep(0.45, 0.95, vein) * (0.45 + 0.55 * pools));
}
