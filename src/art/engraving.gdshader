shader_type spatial;
// Lays the picture of an engraving over the stone. It is larger than it is shown, so every pixel takes
// four spots of it. Where there is nothing black counts too: that gives the letters a crisp dark
// outline.
render_mode unshaded, shadows_disabled;

uniform sampler2D picture : source_color, filter_linear;

void fragment() {
	vec2 across = dFdx(UV) * 0.25;
	vec2 down = dFdy(UV) * 0.25;
	vec4 found = (texture(picture, UV - across - down) + texture(picture, UV + across - down)
		+ texture(picture, UV - across + down) + texture(picture, UV + across + down)) / 4.0;
	ALBEDO = found.rgb;
	ALPHA = found.a;
}
