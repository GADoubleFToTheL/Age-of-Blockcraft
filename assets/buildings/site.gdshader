shader_type spatial;
render_mode cull_disabled;
// Baustelle: zeichnet ein Haus nur, so weit es schon steht, siehe Models.show_site. Kleine Teile (Stein, Schindel, Fass) sind ganz da oder noch gar nicht,
// Wände und Pfosten enden stufig, als lägen die obersten Bretter noch nicht alle. Von innen sieht man rohes Holz: So hat das offene Haus keine Löcher.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0); // Volksfarbe beim Stoff, dunkel bei Glut: Auf der Baustelle brennt noch nichts
uniform vec4 raw : source_color = vec4(0.83, 0.64, 0.40, 1.0); // frisch geschnittenes Holz
instance uniform vec3 built = vec3(9.0); // so hoch steht es (y); über Kopfhöhe reicht es nur bis x und z, denn der Dachrand kommt zuletzt und macht dem Gerüst Platz

varying vec3 place;
varying vec3 world_place;
varying float upright; // Wand 1, Decke 0: Eine Decke liegt auf einmal da, sonst schwebten Fetzen davon in der Luft

void vertex() {
	place = VERTEX;
	world_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upright = length(NORMAL.xz);
}

void fragment() {
	float side = place.y < 1.9 ? 9.0 : min(built.x - abs(place.x), built.z - abs(place.z)) - 0.12;
	bool small = COLOR.a < 0.999; // tools/malen/zimmerei.py: Der Alphawert nennt die Höhe des kleinen Teils
	vec2 cell = floor((place.xz + 0.05 * sin(place.zx * 9.0)) * 4.3); // etwa viertel Blöcke, ungleich breit
	float left = min(built.y - place.y + 0.3 * min(built.y, 1.0) * upright * (fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453) - 0.5), side); // so weit ist es bis zur Kante
	if (small ? COLOR.a * 6.0 > built.y : left < 0.0) {
		discard;
	}
	vec3 paint = texture(painting, UV).rgb;
	if (FRONT_FACING && (small || left > 0.05)) {
		ALBEDO = paint * COLOR.rgb * dye.rgb;
		NORMAL_MAP = texture(relief, UV).rgb;
	} else {
		ALBEDO = mix(raw.rgb, paint, 0.4) * mix(1.0, 0.25, clamp(left / 1.2, 0.0, 1.0)); // unten im Haus ist es dunkler
	}
	ALBEDO = by_night(ALBEDO);
	AO = skylight(world_place);
	FOG = haze(world_place - CAMERA_POSITION_WORLD);
	ROUGHNESS = 1.0;
}
