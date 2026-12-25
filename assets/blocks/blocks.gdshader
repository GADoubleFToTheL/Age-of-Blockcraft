shader_type spatial;
// Oberfläche aller Blöcke, siehe scripts/world/block_library.gd. Die Bilder liegen als Stapel vor: jedes hat eigene Verkleinerungen,
// ferne Flächen laufen also nicht ineinander. Jeder Block nimmt nach seinem Platz in der Welt eine andere Fassung seines Bildes,
// dazu kommen weiche Farbflecken über viele Blöcke: große Flächen wiederholen sich nicht sichtbar.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

// repeat_disable: sonst rutscht an der Unterkante der Grasseite der obere Grasrand herein und zieht unter jedem Grasblock einen grünen Strich
uniform sampler2DArray pictures : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray reliefs : filter_linear_mipmap_anisotropic, repeat_disable; // rot und grün: Neigung, blau: Rauheit
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform int layers = 1; // Bilder im Stapel
uniform int variants[256]; // Fassungen je Bild, am Platz der ersten Fassung: eine einzige oder gerade viele
#ifdef MAP // Kartenansicht (BlockLibrary.set_map_view): Verdeckt ein Baum ein Gebäude, wird er ganz weggelassen
uniform int plants[256]; // 1 = Bild von Stamm oder Laub
uniform sampler2D roofs : filter_nearest, repeat_disable; // je Blocksäule Boden und Dach des Gebäudes dort (rot und grün), siehe BlockLibrary.roof_image
uniform sampler2D trees : filter_nearest, repeat_disable; // je 8×8-Feld Mitte des Stamms (rot und grün), Spitze (blau) und halbe Breite (alpha) seines Baums, siehe BlockLibrary.tree_image
uniform vec2 roofs_corner; // Blocksäule des ersten Bildpunkts
global uniform float map_lamp; // so viel heller als nachts steht die Karte in der Dämmerung
#endif

varying flat int first;
varying flat vec3 side;
varying vec3 place;
#ifdef MAP
varying vec3 ground;
#endif

void vertex() {
	float x = UV.x * float(layers);
	first = int(floor(x));
	UV.x = x - floor(x);
	side = NORMAL;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef MAP
	if (plants[first] == 1) { // Entschieden wird je Baum: Er ist ganz da oder ganz weg, auch sein Schatten. Je Bildpunkt blieben Fetzen und Stummel stehen
		vec2 area = vec2(textureSize(roofs, 0));
		vec3 cube = place - NORMAL * 0.5 + TANGENT * (0.5 - UV.x) + BINORMAL * (UV.y - 0.5); // Mitte des Blocks
		vec4 tree = textureLod(trees, (cube.xz - roofs_corner) / area, 0.0);
		vec3 top = tree.rbg;
		vec2 off = abs(cube.xz - top.xz);
		if (max(off.x, off.y) < tree.a && cube.y < top.y) { // sonst hat ihn jemand gesetzt
			vec3 line = top - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
			float far = length(line.xz);
			for (int i = 0; i < 66; i++) { // drei Spuren so breit wie die Krone, 30 Blöcke weit: So weit steht der höchste Baum am oberen Bildrand höchstens vor dem Boden dahinter
				vec3 aside = vec3(-line.z, 0.0, line.x) / far * (tree.a - 0.1) * float(i % 3 - 1);
				float behind = float(i / 3) * 1.5 - 1.5;
				vec2 spot = (top + aside + (line + aside) * behind / far).xz;
				vec2 roof = textureLod(roofs, (spot - roofs_corner) / area, 0.0).rg;
				if (roof.g > roof.r && roof.r < top.y + line.y / far * max(behind - 2.0, 0.0)) {
					VERTEX = vec3(0.0); // alle Ecken auf einem Punkt: nichts zu zeichnen
					break;
				}
			}
		}
	}
#endif
	// Ganz im Dunst ist nichts zu zeichnen: Dort steht der Himmel selbst, sonst schnitte der Block Kanten in die Wolken
	vec3 middle = floor(place - NORMAL * 0.5 + TANGENT * (0.5 - UV.x) + BINORMAL * (UV.y - 0.5)) + 0.5; // gerundet: an allen vier Ecken derselbe
	if (distance(middle, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > haze_range.y) {
		VERTEX = vec3(0.0);
	}
}

uint scramble(ivec3 p) {
	uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + uint(p.z) * 1440662683u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return h ^ (h >> 16u);
}

void fragment() {
	ivec3 block = ivec3(floor(place - side * 0.5));
	uint number = scramble(block);
	uvec3 code = uvec3(block >> ivec3(1)) & uvec3(1023u);
	code ^= code >> uvec3(1u); // Gray-Code: Zwei Blöcke weiter kippt genau ein Bit, die Zahl der Einsen ändert sich um eins
	uint ones = (code.x | code.y << 10u | code.z << 20u) ^ scramble(block & ivec3(1));
	ones -= (ones >> 1u) & 0x55555555u; ones = (ones & 0x33333333u) + ((ones >> 2u) & 0x33333333u); ones = ((ones + (ones >> 4u)) & 0x0F0F0F0Fu) * 0x01010101u >> 24u; // Einsen zählen, bitCount() kennt der Ersatz-Renderer für alte Rechner nicht
	int pairs = variants[first] / 2;
	// Nebenan entscheidet ein Schachbrett (auch um die Ecke), zwei Blöcke weiter die Einsen: Dort steht nie dasselbe Bild
	int version = pairs == 0 ? 0 : 2 * int(ones % uint(pairs)) + ((block.x + block.y + block.z + int(abs(side.x) > 0.5)) & 1);
	vec3 at = vec3(UV, float(first + version));
	vec4 relief = texture(reliefs, at);
	float patch = texture(patches, place.xz * 0.009 + place.y * 0.013).r * 0.6 + texture(patches, place.zx * 0.041 - place.y * 0.03).r * 0.4;
	vec3 tint = mix(vec3(0.86, 0.93, 0.98), vec3(1.10, 1.05, 0.94), smoothstep(0.25, 0.75, patch));
	tint *= 0.985 + 0.03 * float((number >> 8u) & 255u) / 255.0; // mehr zeichnet auf glatten Bildern wie Lehm Kacheln
	vec3 paint = first == 0 ? pow(COLOR.rgb, vec3(2.2)) : texture(pictures, at).rgb * COLOR.rgb * tint; // Feld 0: Block ohne Bild, nur Farbe
	float pale = smoothstep(0.25, 0.55, dot(paint, vec3(0.2126, 0.7152, 0.0722)));
	float sandy = 0.7 * pale * smoothstep(0.0, 0.15, paint.r - paint.g); // Sand behält nachts seine Wärme, sonst läse man ihn als Schnee
	ALBEDO = mix(by_night(paint), paint, sandy);
	// Jede Seite hat ihre feste Helligkeit, aber nur im Umgebungslicht: Sonne und Lampen zeichnen ihre Kanten selbst
	AO = (abs(side.x) > 0.5 ? 0.74 : abs(side.z) > 0.5 ? 0.90 : 1.0) * skylight(place + side * 0.5);
	NORMAL_MAP = vec3(relief.rg, 1.0);
	ROUGHNESS = relief.b;
	SPECULAR = 0.3;
	FOG = haze(place - CAMERA_POSITION_WORLD);
#ifdef MAP
	// Sand und Schnee nehmen nur wenig davon an und liegen silbern im Mondlicht: Blau sähen sie aus wie Wasser, und Leute davor fielen nicht auf
	vec3 silver = pow(map_ground, vec3(0.3));
	silver = mix(silver, vec3(dot(silver, vec3(0.2126, 0.7152, 0.0722))), sandy);
	ground = mix(map_ground, silver, pale);
	ALBEDO *= ground;
#endif
}

#ifdef MAP
// Das Blau liegt satt im Schatten. Im Mondlicht ist das Gras noch zu ahnen, und im Schein der Lampen hat der Boden seine eigenen Farben: So sind Häuser und
// Fackeln warme Inseln in der Nacht
void light() {
	vec3 own = LIGHT_IS_DIRECTIONAL ? sqrt(ground) : pow(ground, vec3(1.25)) * map_lamp;
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI / own;
}
#endif
