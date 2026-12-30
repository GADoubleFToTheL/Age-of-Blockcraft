shader_type spatial;
// Lebensbalken über Leuten und Gebäuden (Combat.make_health_bar), immer zur Kamera gedreht. Der Gegner hat dazu einen hellen Rand und darunter ein
// Dreieck in der Farbe seines Volks, das auf ihn zeigt: So erkennt ihn auch, wer Rot und Grün schlecht unterscheidet. Unverletzt trägt er nur
// das Dreieck. Alle Maße in Blöcken.
render_mode unshaded, skip_vertex_transform, shadows_disabled;
#include "res://assets/sky/haze.gdshaderinc"

instance uniform float width = 0.8;
instance uniform float ratio = 1.0; // Leben, 1 = voll
instance uniform float foe = 0.0; // 1 = Gegner
instance uniform vec3 foe_color : source_color = vec3(1.0, 0.36, 0.2); // die Farbe seines Volks

uniform vec3 full_color : source_color = vec3(0.36, 0.72, 0.24);
uniform vec3 low_color : source_color = vec3(0.86, 0.22, 0.13);
uniform vec3 border_color : source_color = vec3(0.96, 0.92, 0.84);
uniform vec3 dark_color : source_color = vec3(0.1, 0.075, 0.07);

const float HEIGHT = 0.11;
const float BORDER = 0.024;
const float LINE = 0.026; // dunkle Linie ganz außen
const float ROUND = 0.07; // so weich sind die Ecken
const vec2 MARK = vec2(0.17, 0.19); // halbe Breite und Höhe des Dreiecks …
const float TIP = -0.2; // … und so hoch seine Spitze
const float MIDDLE = TIP + MARK.y + BORDER + HEIGHT * 0.5; // auf seiner Oberkante sitzt der Balken
const float NARROW = 0.8; // Balken eines Menschen: So breit …
const float SMALLEST = 0.025; // … bleibt er auch aus der Ferne und in der Karte, als Anteil der Bildhöhe …
const float LARGEST = 0.105; // … und breiter wird aus der Nähe keiner, auch nicht der eines Hauses: Sonst verdeckt er, wem er gehört

varying flat float wide;
varying vec2 at;

// Das größere von beiden, der Knick dazwischen gerundet
float bend(float a, float b) {
	float near = max(ROUND - abs(a - b), 0.0);
	return max(a, b) + near * near / (4.0 * ROUND);
}

void vertex() {
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float high = 2.0 * -middle.z / abs(PROJECTION_MATRIX[1][1]); // so viele Blöcke passen dort von unten nach oben ins Bild
	float grow = clamp(1.0, SMALLEST * high / NARROW, LARGEST * high / NARROW);
	wide = clamp(width, NARROW * grow, LARGEST * high) / grow; // über einem Gebäude wird er in der Ferne nur dicker, nicht breiter
	vec2 rim = vec2(LINE + BORDER);
	vec2 low = vec2(-0.5 * wide, TIP) - rim * 2.0; // zweimal: Die Spitze des Dreiecks ragt weiter heraus
	vec2 top = vec2(0.5 * wide, MIDDLE + HEIGHT * 0.5) + rim;
	at = mix(low, top, VERTEX.xy + 0.5);
	VERTEX = middle + vec3(at * grow, 0.0);
}

void fragment() {
	// Abstände vom Rand des Balkens und des Dreiecks, innen unter 0
	vec2 beyond = abs(at - vec2(0.0, MIDDLE)) - vec2(wide, HEIGHT) * 0.5;
	float bar = ratio < 1.0 ? bend(beyond.x, beyond.y) : 1.0;
	float mark = mix(1.0, bend(at.y - TIP - MARK.y, (abs(at.x) * MARK.y - (at.y - TIP) * MARK.x) / length(MARK)), foe);
	float shape = min(bar, mark) - BORDER * foe;
	float dot = fwidth(at.y); // ein Bildpunkt: so weich sind die Kanten
	float light = 0.8 + 0.4 * smoothstep(-0.5, 0.5, (at.y - MIDDLE) / HEIGHT); // oben heller, unten dunkler, wie rund
	vec3 life = mix(dark_color, mix(mix(low_color, full_color, ratio), foe_color, foe) * light, clamp(((ratio - 0.5) * wide - at.x) / dot + 0.5, 0.0, 1.0));
	vec3 inside = mix(foe_color, life, clamp(0.5 - bar / dot, 1.0 - foe, 1.0)); // eigene Leute haben kein Dreieck, bei ihnen darf seine Farbe am Rand nicht durchscheinen
	inside = mix(inside, border_color, foe * clamp(min(bar, mark) / dot + 0.5, 0.0, 1.0));
	ALBEDO = mix(inside, dark_color, clamp(shape / dot + 0.5, 0.0, 1.0));
	ALPHA = clamp((LINE - shape) / dot + 0.5, 0.0, 1.0);
	FOG = haze(mat3(INV_VIEW_MATRIX) * VERTEX);
}
