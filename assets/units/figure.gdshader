shader_type spatial;
// Oberfläche aller Figuren, siehe scripts/units/figure.gd. Die Bilder malt tools/malen/figuren.py.
// Der Alpha-Kanal sagt, wo die Volksfarbe hinkommt: 1 = nirgends (Haut, Haar, Leder, Waffe), 0,2 = ganz (Stoff in der Volksfarbe).
// Tiefer geht er nicht: Beim Einlesen übermalt Godot Stellen, die es für durchsichtig hält.

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec4 cloth : source_color = vec4(1.0);

void fragment() {
	vec4 paint = texture(picture, UV);
	ALBEDO = paint.rgb * mix(vec3(1.0), cloth.rgb, (1.0 - paint.a) / 0.8);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
