shader_type spatial;
render_mode unshaded;
// Der Schein einer Fähigkeit über einer Figur (Figure.glow): Ihre Kanten leuchten in seiner Farbe, auf den Flächen liegt nur ein Hauch davon.
// So bleiben Gesicht, Rüstung und Volksfarbe zu erkennen. Läge die Farbe überall gleich stark darüber, stünde nachts nur ein Umriss wie aus Pappe da.
// Er ist selbst das Licht: Nachtgrau und das Dunkel unter der Erde gelten für ihn nicht.
#include "res://assets/sky/haze.gdshaderinc"

uniform vec4 glow : source_color = vec4(1.0); // a = so stark an den Kanten

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = glow.rgb;
	ALPHA = glow.a * mix(0.04, 1.0, pow(edge, 4.0));  // sonst färbt er dicht vor den Augen auch schräge Flächen
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
