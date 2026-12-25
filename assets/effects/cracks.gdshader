shader_type spatial;
render_mode unshaded, shadows_disabled;
// Risse auf dem Block, den die Figur abbaut. Die Helligkeit im Bild sagt, ab welchem Fortschritt ein Punkt ein Riss ist.
uniform sampler2D picture : filter_linear_mipmap;
uniform float progress;
varying vec3 spot;
varying vec3 side;

void vertex() {
	spot = VERTEX + 0.5;
	side = abs(NORMAL);
}

void fragment() {
	vec2 at = side.x > 0.5 ? spot.zy : side.y > 0.5 ? spot.xz : spot.xy;
	ALBEDO = vec3(0.02, 0.016, 0.018);
	ALPHA = 0.8 * smoothstep(0.0, 0.05, progress - texture(picture, vec2(at.x, 1.0 - at.y)).r);
}
