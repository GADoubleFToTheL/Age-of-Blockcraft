shader_type spatial;
// So bricht der Block auf, den die Figur abbaut (Bilder: tools/malen/risse.py). Die Deckkraft im Bild sagt, ab welchem Fortschritt ein Punkt offen
// ist, die Farbe, wie hell es dort drinnen ist: halb = genau tint.
#include "res://assets/skylight.gdshaderinc"
const float DEEP = 0.05; // so viele Blöcke tief liegt der Grund: Beim Vorbeigehen verschiebt er sich gegen den Rand
const float BRIM = 0.026; // so breit ist der Schatten, den der Rand von links oben hineinwirft
uniform sampler2D picture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float progress;
uniform vec3 tint : source_color;
varying vec3 spot;
varying vec3 side;
varying vec3 eye;

vec2 on_face(vec3 from) {
	vec2 at = side.x > 0.5 ? from.zy : side.y > 0.5 ? from.xz : from.xy;
	return vec2(at.x, 1.0 - at.y);
}

float open(vec2 at) { return progress - texture(picture, at).a; }

void vertex() {
	spot = VERTEX + 0.5;
	side = abs(NORMAL);
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

void fragment() {
	vec2 at = on_face(spot);
	float here = open(at);
	vec3 color = texture(picture, on_face(spot - eye * DEEP / max(abs(dot(eye, side)), 0.3))).rgb * 2.0 * tint;
	color *= mix(0.45, 1.0, smoothstep(-0.02, 0.03, open(at - BRIM))) * mix(1.2, 1.0, smoothstep(-0.02, 0.02, open(at + BRIM / 2.0)));
	ALBEDO = block_by_night(color);
	AO = skylight((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALPHA = clamp(here / clamp(fwidth(here) * 1.5, 0.004, 0.05), 0.0, 1.0)
		* step(VERTEX.z - behind.z / behind.w, 0.05); // nur, solange der Block dahinter noch zu sehen ist: sonst hingen sie einen Augenblick in der Luft
}
