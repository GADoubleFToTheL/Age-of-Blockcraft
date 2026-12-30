shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, skip_vertex_transform;
// Winkel an den Ecken des angezielten Blocks (BlockInteraction): Bänder, die sich zum Auge drehen und überall gleich dick sind.
// NORMAL = Richtung der Kante, UV.x = Ende (-1 am Eck, 1 innen), UV.y = Seite, COLOR.r = 1 heller Strich, 0 sein dunkler Rand.
const float LINE = 1.5; // halbe Breite in Tausendachtzigsteln der Bildhöhe
const float BORDER = 1.5; // so viel steht der Rand über

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float wide = (LINE + BORDER * (1.0 - COLOR.r)) * 2.0 * max(-at.z, 0.0) / (abs(PROJECTION_MATRIX[1][1]) * 1080.0); // abs: Godot dreht das Bild auf den Kopf, sonst wären die Enden zu kurz statt zu lang
	at += (normalize(cross(at, along)) * UV.y + along * UV.x) * wide;
	VERTEX = at * (0.988 - 0.013 * COLOR.r); // ein wenig näher zum Auge, sonst versinkt die Hälfte im Block daneben; der helle Strich noch näher, sonst trennt ihn der Rand des nächsten an der Ecke
}

void fragment() {
	ALBEDO = mix(vec3(0.010, 0.007, 0.006), vec3(0.905, 0.823, 0.672), COLOR.r);
}
