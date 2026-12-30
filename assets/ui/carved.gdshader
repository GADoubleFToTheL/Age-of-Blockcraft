shader_type canvas_item;
// Ziele, die noch fehlen (GoalsWindow): Ihr Bild steht wie aus dunklem Holz geschnitzt auf dem Regal, nur hell und dunkel, ohne eigene Farbe.

uniform vec3 deep : source_color = vec3(0.09, 0.063, 0.043);
uniform vec3 raised : source_color = vec3(0.6, 0.475, 0.34);

void fragment() {
	COLOR.rgb = mix(deep, raised, pow(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)), 0.75));
}
