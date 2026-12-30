shader_type spatial;
// Oberfläche aller Blöcke, siehe scripts/world/block_library.gd. Die Bilder liegen als Stapel vor: jedes hat eigene Verkleinerungen,
// ferne Flächen laufen also nicht ineinander. Jeder Block nimmt nach seinem Platz in der Welt eine andere Fassung seines Bildes,
// dazu kommen weiche Farbflecken über viele Blöcke: große Flächen wiederholen sich nicht sichtbar.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
#include "res://assets/land.gdshaderinc"
#include "res://assets/blocks/patches.gdshaderinc"

// repeat_disable: sonst rutscht an der Unterkante der Grasseite der obere Grasrand herein und zieht unter jedem Grasblock einen grünen Strich
uniform sampler2DArray pictures : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray reliefs : filter_linear_mipmap_anisotropic, repeat_disable; // rot und grün: Neigung, blau: Rauheit
uniform int layers = 1; // Bilder im Stapel
uniform int variants[256]; // Fassungen je Bild, am Platz der ersten Fassung: eine einzige oder gerade viele
uniform int worn[256]; // Bild, das diese Oberseite zeigt, wo sie ausgetreten ist (WornGround), 0 = dort läuft sich nichts ab
uniform sampler2D tracks : filter_linear, repeat_disable, hint_default_black; // je Blocksäule, wie ausgetreten sie ist
uniform vec2 tracks_corner; // Blocksäule des ersten Bildpunkts
#ifdef MAP // Kartenansicht (BlockLibrary.set_map_view): Verdeckt ein Baum ein Gebäude, wird er ganz weggelassen
uniform int plants[256]; // 1 = Bild von Stamm oder Laub
uniform sampler2D roofs : filter_nearest, repeat_disable; // je Blocksäule Boden und Dach des Gebäudes dort (rot und grün), siehe BlockLibrary.roof_image
uniform sampler2D trees : filter_nearest, repeat_disable; // je 8×8-Feld Mitte des Stamms (rot und grün), Spitze (blau) und halbe Breite (alpha) seines Baums, siehe BlockLibrary.tree_image
uniform vec2 roofs_corner; // Blocksäule des ersten Bildpunkts
global uniform float map_lamp; // so viel heller als nachts steht die Karte in der Dämmerung
const vec3 EARTH_AT_NIGHT = vec3(0.65, 1.08, 0.75); // sonst läge sie lachsrot im Schein der Fackeln statt golden …
#else
const vec3 EARTH_AT_NIGHT = vec3(0.82, 1.04, 0.87); // … und lila im Mondlicht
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
	vec3 corner = COLOR.rgb; // Schatten in den Ecken
#ifdef MAP
	if (plants[first] == 0) corner = side.y > 0.5 ? corner * corner : sqrt(corner) * 1.33; // Oben ein dunkler Fuß, Wände hell: So liest man von oben die Höhe
#endif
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
	vec3 picture = texture(pictures, at).rgb;
	float patch = patch_at(place);
	float luck = 0.985 + 0.03 * float((number >> 8u) & 255u) / 255.0; // mehr zeichnet auf glatten Bildern wie Lehm Kacheln
	vec3 tint = patch_tint(patch, picture) * luck;
	vec3 paint = first == 0 ? pow(COLOR.rgb, vec3(2.2)) : picture * corner * tint; // Feld 0: Block ohne Bild, nur Farbe
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	int below = side.y > 0.5 ? worn[first] : 0;
	float wear = below == 0 ? 0.0 : textureLod(tracks, (place.xz - tracks_corner) / vec2(textureSize(tracks, 0)), 0.0).r;
	vec3 trodden = vec3(1.0); // zählt erst nach dem Grau der Nacht
	if (wear > 0.0) {
		float spot = textureLod(patches, place.xz * 0.21, 0.0).r;
		wear += (spot - 0.5) * 0.9 * smoothstep(0.0, 0.3, wear); // ausgefranst
		if (below == first) { // Sand bleibt Sand, nur glatter und dunkler. Eine Kante sähe darin aus wie ein Riss
			float pressed = smoothstep(0.1, 0.8, wear);
			paint = mix(paint, textureLod(pictures, at, 8.0).rgb * corner * tint, 0.7 * pressed);
			relief.rg = mix(relief.rg, vec2(0.5), 0.7 * pressed);
			trodden -= 0.24 * pressed;
		} else {
			wear -= dot(picture - textureLod(pictures, at, 8.0).rgb, vec3(2.5)); // helle Halme stehen über den Rand
			float soft = clamp(0.5 * max(length(dx), length(dy)), 0.03, 0.4);
			float bare = smoothstep(0.5 - soft, 0.5 + soft, wear);
			vec3 earth_at = vec3(UV, float(below + version % variants[below]));
			vec3 earth = textureGrad(pictures, earth_at, dx, dy).rgb;
			earth *= corner * patch_tint(patch, earth) * luck;
			earth *= mix(0.78, 1.0, smoothstep(0.5, 0.72, wear)) * (0.88 + 0.24 * spot); // am Rand steht das Gras höher als die Erde
			paint *= mix(vec3(1.0), vec3(1.10, 0.92, 0.76), smoothstep(0.10, 0.45, wear)); // vorher legen sich die Halme und werden gelb
			paint = mix(paint, earth, bare);
			relief = mix(relief, textureGrad(reliefs, earth_at, dx, dy), bare);
			trodden = mix(trodden, EARTH_AT_NIGHT, bare * smoothstep(0.1, 0.45, night_grey));
		}
	}
#ifdef MAP
	vec2 spot = place.xz - land_map_corner;
	ivec2 column = ivec2(floor(spot));
	if (side.y > 0.5 && on_land_map(column) && abs(ground_at(column) - place.y) < 0.1) { // eine Geländestufe fängt oben Licht, auch die, deren Wand man nicht sieht
		vec2 off = spot - vec2(column) - 0.5;
		vec2 drop = place.y - vec2(ground_at(column + ivec2(off.x > 0.0 ? 1 : -1, 0)), ground_at(column + ivec2(0, off.y > 0.0 ? 1 : -1)));
		vec2 rim = smoothstep(vec2(0.28), vec2(0.42), abs(off)) * clamp(drop, 0.0, 1.0);
		paint *= 1.0 + mix(0.45, 0.25, max(paleness(paint), clamp(wear, 0.0, 1.0))) * max(rim.x, rim.y);
	}
#endif
	ALBEDO = block_by_night(paint) * trodden;
	// Jede Seite hat ihre feste Helligkeit, aber nur im Umgebungslicht: Sonne und Lampen zeichnen ihre Kanten selbst
	AO = (abs(side.x) > 0.5 ? 0.74 : abs(side.z) > 0.5 ? 0.90 : 1.0) * skylight(place + side * 0.5);
	NORMAL_MAP = vec3(relief.rg, 1.0);
	ROUGHNESS = relief.b;
	SPECULAR = 0.3;
	FOG = haze(place - CAMERA_POSITION_WORLD);
#ifdef MAP
	// Sand und Schnee nehmen nur wenig davon an und liegen silbern im Mondlicht: Blau sähen sie aus wie Wasser, und Leute davor fielen nicht auf
	vec3 silver = pow(map_ground, vec3(0.3));
	vec3 warm = mix(vec3(1.0), vec3(1.6, 1.0, 0.4), smoothstep(0.42, 0.55, night_grey)) * (1.0 - 0.2 * smoothstep(0.1, 0.4, night_grey)); // grau läse man Sand als Schnee, in der Dämmerung färbt ihn schon die Sonne
	silver = mix(silver, dot(silver, vec3(0.2126, 0.7152, 0.0722)) * warm, sandiness(paint));
	ground = mix(map_ground, silver, paleness(paint));
	ALBEDO *= ground;
	ground *= pow(trodden, vec3(0.4)); // im Schein der Lampen nur halb: ganz ohne Rot wäre die Erde dort so grün wie das Gras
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
