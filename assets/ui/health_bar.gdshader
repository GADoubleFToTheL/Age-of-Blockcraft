shader_type spatial;
// Lebensbalken über Leuten und Gebäuden (Combat.make_health_bar), immer zur Kamera gedreht. Der Gegner hat dazu einen hellen Rand und ein
// Dreieck: So erkennt ihn auch, wer Rot und Grün schlecht unterscheidet. Alle Maße in Blöcken.
render_mode unshaded, skip_vertex_transform, shadows_disabled;
#include "res://assets/sky/haze.gdshaderinc"

instance uniform float width = 0.8;
instance uniform float ratio = 1.0; // Leben, 1 = voll
instance uniform float foe = 0.0; // 1 = Gegner
instance uniform vec3 foe_color : source_color = vec3(1.0, 0.36, 0.2); // die Farbe seines Volks

uniform vec3 full_color : source_color = vec3(0.2, 0.85, 0.2);
uniform vec3 low_color : source_color = vec3(0.9, 0.15, 0.1);
uniform vec3 border_color : source_color = vec3(1.0, 0.98, 0.92);
uniform vec3 dark_color : source_color = vec3(0.09, 0.08, 0.07);

const float HEIGHT = 0.12;
const float BORDER = 0.04;
const float LINE = 0.03; // dunkle Linie ganz außen
const float TIP = 0.13; // so hoch über der Mitte des Balkens beginnt das Dreieck
const vec2 MARK = vec2(0.2, 0.28); // seine halbe Breite und Höhe
const float NARROW = 0.8; // Balken eines Menschen: So breit …
const float SMALLEST = 0.025; // … bleibt er auch aus der Ferne und in der Karte, als Anteil der Bildhöhe

varying flat float wide;
varying vec2 at;

void vertex() {
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	float grow = max(1.0, SMALLEST * 2.0 * -middle.z / (abs(PROJECTION_MATRIX[1][1]) * NARROW));
	wide = max(width / grow, NARROW); // über einem Gebäude wird er in der Ferne nur dicker, nicht breiter
	vec2 corner = vec2(wide, HEIGHT) * 0.5 + LINE + BORDER * foe;
	at = mix(-corner, vec2(corner.x, mix(corner.y, TIP + MARK.y + LINE, foe)), VERTEX.xy + 0.5);
	VERTEX = middle + vec3(at * grow, 0.0);
}

void fragment() {
	// Abstände vom Rand des Balkens und des Dreiecks, innen unter 0
	vec2 beyond = abs(at) - vec2(wide, HEIGHT) * 0.5;
	float bar = max(beyond.x, beyond.y);
	float mark = max(at.y - TIP - MARK.y, (abs(at.x) * MARK.y - (at.y - TIP) * MARK.x) / length(MARK));
	float shape = mix(bar, min(bar - BORDER, mark), foe);
	float dot = fwidth(at.y); // ein Bildpunkt: so weich sind die Kanten
	vec3 life = mix(dark_color, mix(mix(low_color, full_color, ratio), foe_color, foe), clamp(((ratio - 0.5) * wide - at.x) / dot + 0.5, 0.0, 1.0));
	vec3 inside = mix(life, border_color, foe * clamp(bar / dot + 0.5, 0.0, 1.0));
	ALBEDO = mix(inside, dark_color, clamp(shape / dot + 0.5, 0.0, 1.0));
	ALPHA = clamp((LINE - shape) / dot + 0.5, 0.0, 1.0);
	FOG = haze(mat3(INV_VIEW_MATRIX) * VERTEX);
}
