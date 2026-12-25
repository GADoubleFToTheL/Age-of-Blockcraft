shader_type spatial;
render_mode unshaded, shadows_disabled;
// Risse auf dem Block, den die Figur abbaut. Die Helligkeit im Bild sagt, ab welchem Fortschritt ein Punkt ein Riss ist.
uniform sampler2D picture : filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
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
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALPHA = 0.8 * smoothstep(0.0, 0.05, progress - texture(picture, vec2(at.x, 1.0 - at.y)).r)
		* step(VERTEX.z - behind.z / behind.w, 0.05); // nur, solange der Block dahinter noch zu sehen ist: sonst hingen sie einen Augenblick in der Luft
}
