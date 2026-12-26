shader_type spatial;
// Was in der Ich-Sicht in der Hand liegt und kein Modell hat, siehe scripts/player/held_item.gd: ein Block oder das Bild aus dem Inventar.
// Nachts grauer und im Stollen dunkel wie die Welt ringsum.
#include "res://assets/skylight.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0); // die Farbe, wenn es kein Bild gibt
uniform float shown = 1.0; // so viel vom Bild, von oben gezählt: Bei Blöcken liegen mehrere Fassungen untereinander

varying vec3 side;

void vertex() {
	side = abs(NORMAL);
	UV.y *= shown;
	Z_CLIP_SCALE = 0.1; // wie Models.near
}

void fragment() {
	vec4 paint = texture(painting, UV) * dye;
	ALBEDO = block_by_night(paint.rgb);
	ALPHA = paint.a;
	ROUGHNESS = 0.9;
	AO = (side.x > 0.5 ? 0.74 : side.z > 0.5 ? 0.90 : 1.0) * skylight(NODE_POSITION_WORLD); // wie in blocks.gdshader
}
