shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// A thin wisp of smoke out of a vent. Red is the moment of a puff, and it always faces the camera.

uniform vec3 color : source_color = vec3(0.42, 0.33, 0.35);
uniform float tall = 0.4;
uniform float high = 1.0;
varying float shown;

void vertex() {
	float beat = TIME * 0.28 + COLOR.r;
	float age = fract(beat);
	float size = mix(0.10, 0.26, age);
	vec3 middle = vec3(0.07 * sin(age * 5.0 + floor(beat) * 2.0), 0.12 + 0.85 * age - MODEL_MATRIX[3].y, 0.0);
	// Above the lava when that is up.
	middle.y += 0.6 * high * smoothstep(0.6, 1.0, 1.0 + MODEL_MATRIX[3].y / tall);
	vec2 corner = (UV - 0.5) * 2.0 * size;
	VERTEX = middle + (INV_VIEW_MATRIX[0].xyz * corner.x - INV_VIEW_MATRIX[1].xyz * corner.y);
	shown = smoothstep(0.0, 0.2, age) * smoothstep(1.0, 0.4, age);
}

void fragment() {
	float far = length(UV - 0.5) * 2.0;
	ALBEDO = color;
	ALPHA = 0.26 * shown * smoothstep(1.0, 0.25, far);
}
