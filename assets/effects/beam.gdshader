shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Die Lichtsäule des Großen Portals: ein Rohr um die Senkrechte (Halbmesser und Höhe 1), innen weiß, zum Rand hin blau und durchsichtig.
// Sie ist selbst das Licht: Nachtgrau und das Dunkel unter der Erde gelten für sie nicht. Und sie zeigt den Weg, darum auch kein Dunst: Man sieht
// sie weiter als jeden Hügel. Nur ihr Fuß versinkt dort, sonst endete sie hart an einem Hügel, den der Dunst schon verschluckt hat.
#include "res://assets/sky/haze.gdshaderinc"

const float TALL = 240.0; // Blöcke
const float DEEP = 3.0; // so weit reicht das Rohr unter den Fuß, sonst finge seine nahe Wand von unten gesehen zu hoch an
const float WIDE = 2.6; // Halbmesser samt Schein; der helle Kern ist ein Fünftel davon
const vec3 BLUE = vec3(0.028, 0.262, 1.0); // #2f8cff
const vec3 PALE = vec3(0.171, 0.708, 1.0); // #73dbff

uniform float rise = 1.0; // 0 = noch nicht da, 1 = bis in den Himmel
uniform float cut = 0.0; // 1 = von unten her ganz erloschen
uniform float power = 1.0; // 1 = ruhig, mehr = heller und breiter

varying vec3 place;
varying flat float wide;
varying flat float away; // so weit steht man von ihr weg

void vertex() {
	away = distance(NODE_POSITION_WORLD.xz, CAMERA_POSITION_WORLD.xz);
	wide = WIDE * power * (1.0 + away / 100.0); // in der Ferne wäre sie sonst nur ein Strich
	VERTEX = vec3(VERTEX.x * wide, mix(-DEEP, TALL * rise, VERTEX.y + 0.5), VERTEX.z * wide);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 middle = NODE_POSITION_WORLD.xz;
	if (FRONT_FACING == (away < wide)) { discard; } // nur eine Wand: die nähere, von innen die ferne
	vec3 way = place - CAMERA_POSITION_WORLD;
	vec2 side = (place.xz - middle) / wide;
	vec2 look = normalize(way.xz);
	float off = abs(side.x * look.y - side.y * look.x); // 0 = mitten hindurch, 1 = am Rand vorbei
	// So viele Blöcke über dem Fuß geht der Blick an der Mitte vorbei. An der Wand gemessen stünde sie von oben gesehen vor dem Portal.
	float up = way.y * max(dot(middle - CAMERA_POSITION_WORLD.xz, look), 0.0) / length(way.xz) + CAMERA_POSITION_WORLD.y - NODE_POSITION_WORLD.y;
	float flow = 0.5 + 0.5 * sin(atan(side.x, side.y) * 3.0 + up * 0.28 - TIME * 4.0); // schraubt sich hinauf
	float core = 1.0 - smoothstep(0.08, 0.26 + 0.05 * flow, off);
	float body = 1.0 - smoothstep(0.18, 0.62, off);
	float glow = (1.0 - off) * (1.0 - off);
	ALBEDO = mix(mix(BLUE, PALE, body), vec3(1.0), core);
	float part = max(max(core, body * (0.55 + 0.25 * flow)), glow * 0.40) * min(power, 1.0);
	part *= smoothstep(0.0, 3.2, up) * (1.0 - smoothstep(0.35, 1.0, up / TALL)) * (1.0 - smoothstep(0.9, 1.0, up / (TALL * rise)));
	part *= smoothstep(cut * TALL - 16.0, cut * TALL, up); // cut = 0: ganz da
	part *= mix(0.15, 1.0, smoothstep(1.0, 6.0, away)); // wer im Licht steht, sieht trotzdem hinaus
	part *= mix(1.0, smoothstep(0.03, 0.28, way.y / length(way)), smoothstep(haze_range.x, haze_range.y, length(way.xz)));
	ALPHA = part;
}
