shader_type canvas_item;
// Ziele, die noch fehlen (GoalsWindow): Ihr Bild steht wie aus dunklem Holz geschnitzt auf dem Regal, nur hell und dunkel, ohne eigene Farbe.
// Die Bilder sind außen dunkel umrandet und verschwänden im dunklen Regal: Darum läuft am Umriss eine helle Kante entlang.

uniform vec3 deep : source_color = vec3(0.17, 0.122, 0.085);
uniform vec3 raised : source_color = vec3(0.66, 0.525, 0.38);
uniform vec3 rim : source_color = vec3(0.7, 0.56, 0.4);
uniform float width = 0.022; // der Kante, als Anteil am ganzen Bild

void fragment() {
	float inside = COLOR.a;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		inside = min(inside, texture(TEXTURE, UV + width * vec2(cos(angle), sin(angle))).a);
	}
	COLOR.rgb = mix(mix(deep, raised, pow(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)), 0.75)), rim, COLOR.a - inside);
}
