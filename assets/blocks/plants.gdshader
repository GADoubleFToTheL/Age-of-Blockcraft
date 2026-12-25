shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;
// Gras, Blumen, Pilze und Steinchen: kleine Modelle im Block-Netz, alle mit einem Bild (plants.png). Jede Pflanze dreht sich zufällig um die Mitte ihrer Zelle,
// damit sie nicht in Reihen stehen, und wiegt sich im Wind. Von 48 bis 60 Blöcken schrumpft sie weg, Schatten wirft sie keinen, in der Karte fehlt sie.
#include "res://assets/skylight.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool hidden = false; // siehe BlockLibrary.set_map_view

varying vec3 place;

void vertex() {
	vec3 cell = floor(VERTEX + vec3(0.0, 0.02, 0.0)); // Pflanzen stehen auf dem Boden ihrer Zelle, nie auf deren Rand
	vec3 at = VERTEX - cell - vec3(0.5, 0.0, 0.5);
	float luck = fract(sin(dot(cell.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float turn = luck * TAU;
	at.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at.xz;
	at *= 0.88 + 0.24 * fract(luck * 7.31);
	vec2 wind = vec2(sin(TIME * 1.7 + cell.x * 0.7 + cell.z * 0.4), cos(TIME * 1.3 + cell.z * 0.8 - cell.x * 0.3)) * 0.07;
	at.xz += wind * at.y * at.y;
	at *= 1.0 - smoothstep(48.0, 60.0, distance(CAMERA_POSITION_WORLD, cell));
	if (hidden || IN_SHADOW_PASS) at = vec3(0.0);
	place = cell + vec3(0.5, 0.0, 0.5) + at;
	VERTEX = place;
	NORMAL = vec3(0.0, 1.0, 0.0); // Licht wie auf dem Boden darunter, sonst steht dunkles Gras auf heller Wiese
}

void fragment() {
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = by_night(texture(painting, UV).rgb);
	AO = skylight(place);
	ROUGHNESS = 1.0;
}
