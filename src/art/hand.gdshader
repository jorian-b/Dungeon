shader_type spatial;
// The hand of the tutorials: bone in the violet light of the dungeon, with a wrist that fades out.
render_mode unshaded, depth_draw_always;

uniform float strength = 1.0;
varying vec3 spot;
varying vec3 up;

void vertex() {
	spot = VERTEX;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float light = smoothstep(-0.55, 1.0, dot(normalize(up), normalize(vec3(-0.55, 0.75, -0.2))));
	vec3 color = mix(vec3(0.27, 0.25, 0.46), vec3(0.82, 0.74, 0.68), light);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(color, vec3(1.0, 0.99, 0.96), rim * 0.18);
	ALPHA = strength * (1.0 - smoothstep(0.03, 0.24, spot.z));
}
