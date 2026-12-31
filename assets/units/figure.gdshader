shader_type spatial;
// Oberfläche aller Figuren, siehe scripts/units/figure.gd. Die Bilder malt tools/malen/figuren.py.
// Der Alpha-Kanal sagt, wo die Volksfarbe hinkommt: 1 = nirgends (Haut, Haar, Leder, Waffe), 0,2 = ganz (Stoff in der Volksfarbe).
// Tiefer geht er nicht: Beim Einlesen übermalt Godot Stellen, die es für durchsichtig hält.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec4 cloth : source_color = vec4(1.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 paint = texture(picture, UV);
	// Weit weg mischt das verkleinerte Bild Stoff mit Haut und Leder daneben, die Volksfarbe wird blass. Ab 20 Blöcken gleicht das hier aus,
	// damit man Freund und Feind auch auf der ganz weggezoomten Karte (80) sofort trennt.
	float far = smoothstep(20.0, 70.0, -VERTEX.z);
	float dye = min((1.0 - paint.a) / 0.8 * (1.0 + 2.0 * far), 1.0);
	vec3 color = mix(paint.rgb * mix(vec3(1.0), cloth.rgb, dye), cloth.rgb, 0.7 * far * dye);
	ALBEDO = mix(color, by_night(color), 0.36); // nachts verlieren Leute nur ein Drittel so viel Farbe wie Haus und Boden (0,2 statt 0,55): Sonst stünden sie da wie aus Stein
	EMISSION = color * dye * 0.45 * (1.0 - map_ground.r); // nachts in der Karte: Im blauen Licht wäre jedes Rot fast schwarz, dabei zählt dort vor allem, wer Freund und wer Feind ist
	AO = skylight(place);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
