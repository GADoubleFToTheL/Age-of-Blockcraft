shader_type spatial;
// Lebensbalken über Leuten und Gebäuden (Combat.make_health_bar), immer zur Kamera gedreht: eigene grün, die des Gegners rot, egal welches Volk. Er hat
// dazu einen hellen Rand und darunter ein Dreieck, das auf ihn zeigt: So erkennt ihn auch, wer Rot und Grün schlecht unterscheidet. Unverletzt trägt er
// nur das Dreieck. Alle Maße in Blöcken.
render_mode unshaded, skip_vertex_transform, shadows_disabled;
#include "res://assets/sky/haze.gdshaderinc"

instance uniform float width = 0.8;
instance uniform float ratio = 1.0; // Leben, 1 = voll
instance uniform float foe = 0.0; // 1 = Gegner

global uniform float exposure; // so viel heller stellt die Welt das ganze Bild, nachts und unter der Erde (Daylight)
uniform vec3 foe_color : source_color = vec3(0.89, 0.16, 0.10);
uniform vec3 full_color : source_color = vec3(0.36, 0.72, 0.24);
uniform vec3 low_color : source_color = vec3(0.86, 0.22, 0.13);
uniform vec3 border_color : source_color = vec3(0.96, 0.92, 0.84);
uniform vec3 dark_color : source_color = vec3(0.1, 0.075, 0.07);

const float HEIGHT = 0.11;
const float BORDER = 0.024;
const float LINE = 0.026; // dunkle Linie ganz außen
const float ROUND = 0.07; // so weich sind die Ecken
const vec2 MARK = vec2(0.17, 0.19); // halbe Breite und Höhe des Dreiecks …
const float GROWN = 1.15; // … in der Karte etwas größer als der Balken: Dort sieht man meist nur dieses Dreieck, es darf aber nicht die Reihe dahinter verdecken …
const float TOP = -0.01; // … und so hoch seine Oberkante
const float MIDDLE = TOP + BORDER + HEIGHT * 0.5; // auf ihr sitzt der Balken
const float GAP = 0.007; // Luft zwischen Zeichen und Kopf, als Anteil der Bildhöhe
const vec2 HEAD = vec2(-0.35, 0.28); // der Scheitel unter dem Zeichen (Walker) und so tief ist der Kopf: Von oben gesehen ragt er im Bild höher
const float NARROW = 0.8; // Balken eines Menschen: So breit …
const float SMALLEST = 0.025; // … bleibt er auch aus der Ferne und in der Karte, als Anteil der Bildhöhe …
const float LARGEST = 0.105; // … und breiter wird aus der Nähe keiner, auch nicht der eines Hauses: Sonst verdeckt er, wem er gehört

varying flat float wide;
varying flat vec2 size; // des Dreiecks
varying vec2 at;

// Das größere von beiden, der Knick dazwischen gerundet
float bend(float a, float b) {
	float near = max(ROUND - abs(a - b), 0.0);
	return max(a, b) + near * near / (4.0 * ROUND);
}

void vertex() {
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float high = 2.0 * -middle.z / abs(PROJECTION_MATRIX[1][1]); // so viele Blöcke passen dort von unten nach oben ins Bild
	float away = SMALLEST * high / NARROW; // über 1: weit weg
	float grow = clamp(1.0, away, LARGEST * high / NARROW);
	size = MARK * clamp(away, 1.0, GROWN);
	wide = clamp(width, NARROW * grow, LARGEST * high) / grow; // über einem Gebäude wird er in der Ferne nur dicker, nicht breiter
	vec2 rim = vec2(LINE + BORDER);
	vec2 low = vec2(-0.5 * wide, TOP - size.y) - rim * 2.0; // zweimal: Die Spitze des Dreiecks ragt weiter heraus
	vec2 top = vec2(0.5 * wide, MIDDLE + HEIGHT * 0.5) + rim;
	at = mix(low, top, VERTEX.xy + 0.5);
	float down = INV_VIEW_MATRIX[2].y; // 0 = waagerechter Blick, 1 = senkrecht hinunter
	float head = HEAD.x * sqrt(1.0 - down * down) + HEAD.y * down;
	float lowest = mix(MIDDLE - HEIGHT * 0.5 - LINE, low.y, foe) * grow;
	VERTEX = middle + vec3(at * grow + vec2(0.0, max(head + GAP * high - lowest, 0.0)), 0.0);
}

void fragment() {
	// Abstände vom Rand des Balkens und des Dreiecks, innen unter 0
	vec2 beyond = abs(at - vec2(0.0, MIDDLE)) - vec2(wide, HEIGHT) * 0.5;
	float bar = ratio < 1.0 ? bend(beyond.x, beyond.y) : 1.0;
	float mark = mix(1.0, bend(at.y - TOP, (abs(at.x) * size.y - (at.y - TOP + size.y) * size.x) / length(size)), foe);
	float shape = min(bar, mark) - BORDER * foe;
	float dot = fwidth(at.y); // ein Bildpunkt: so weich sind die Kanten
	float light = 0.8 + 0.4 * smoothstep(-0.5, 0.5, (at.y - MIDDLE) / HEIGHT); // oben heller, unten dunkler, wie rund
	vec3 life = mix(dark_color, mix(mix(low_color, full_color, ratio), foe_color, foe) * light, clamp(((ratio - 0.5) * wide - at.x) / dot + 0.5, 0.0, 1.0));
	vec3 inside = mix(foe_color, life, clamp(0.5 - bar / dot, 1.0 - foe, 1.0)); // eigene Leute haben kein Dreieck, bei ihnen darf seine Farbe am Rand nicht durchscheinen
	inside = mix(inside, border_color, foe * clamp(min(bar, mark) / dot + 0.5, 0.0, 1.0));
	ALBEDO = mix(inside, dark_color, clamp(shape / dot + 0.5, 0.0, 1.0)) / exposure; // sonst brennt das Rot in der Nachtkarte zu Weiß aus
	ALPHA = clamp((LINE - shape) / dot + 0.5, 0.0, 1.0);
	FOG = haze(mat3(INV_VIEW_MATRIX) * VERTEX);
}
