shader_type spatial;
// Oberfläche aller Blöcke, siehe scripts/world/block_library.gd. Die Bilder liegen als Stapel vor: jedes hat eigene Verkleinerungen,
// ferne Flächen laufen also nicht ineinander. Jeder Block nimmt nach seinem Platz in der Welt eine andere Fassung seines Bildes,
// dazu kommen weiche Farbflecken über viele Blöcke: große Flächen wiederholen sich nicht sichtbar.

// repeat_disable: sonst rutscht an der Unterkante der Grasseite der obere Grasrand herein und zieht unter jedem Grasblock einen grünen Strich
uniform sampler2DArray pictures : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray reliefs : filter_linear_mipmap_anisotropic, repeat_disable; // rot und grün: Neigung, blau: Rauheit
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform int layers = 1; // Bilder im Stapel
uniform int variants[128]; // Fassungen je Bild, am Platz der ersten Fassung: eine einzige oder gerade viele
#ifdef MAP // Kartenansicht (BlockLibrary.set_map_view): Wo ein Baum ein Gebäude verdeckt, wird er weggelassen
uniform int plants[128]; // 1 = Bild von Stamm oder Laub
uniform sampler2D roofs : filter_nearest, repeat_disable; // je Blocksäule Boden und Dach des Gebäudes dort (rot und grün), siehe BlockLibrary.roof_image
uniform vec2 roofs_corner; // Blocksäule des ersten Bildpunkts
#endif

varying flat int first;
varying flat vec3 side;
varying vec3 place;

void vertex() {
	float x = UV.x * float(layers);
	first = int(floor(x));
	UV.x = x - floor(x);
	side = NORMAL;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

uint scramble(ivec3 p) {
	uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + uint(p.z) * 1440662683u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return h ^ (h >> 16u);
}

void fragment() {
#ifdef MAP
	if (plants[first] == 1 && !IN_SHADOW_PASS) { // der Schatten des Baums bleibt
		vec3 line = normalize(place - CAMERA_POSITION_WORLD) * 0.8;
		for (int i = 0; i < 32; i++) { // so weit steht der höchste Baum am oberen Bildrand höchstens vor dem Boden dahinter
			vec3 behind = place + line * float(i);
			vec2 roof = textureLod(roofs, (behind.xz - roofs_corner) / vec2(textureSize(roofs, 0)), 0.0).rg;
			if (behind.y > roof.r && behind.y < roof.g) {
				discard;
			}
		}
	}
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
	float patch = texture(patches, place.xz * 0.009 + place.y * 0.013).r * 0.6 + texture(patches, place.zx * 0.041 - place.y * 0.03).r * 0.4;
	vec3 tint = mix(vec3(0.86, 0.93, 0.98), vec3(1.10, 1.05, 0.94), smoothstep(0.25, 0.75, patch));
	tint *= 0.985 + 0.03 * float((number >> 8u) & 255u) / 255.0; // mehr zeichnet auf glatten Bildern wie Lehm Kacheln
	ALBEDO = first == 0 ? pow(COLOR.rgb, vec3(2.2)) : texture(pictures, at).rgb * COLOR.rgb * tint; // Feld 0: Block ohne Bild, nur Farbe
	// Jede Seite hat ihre feste Helligkeit, sonst verschwimmen die Blockkanten im Schatten.
	// shortcut: dämpft auch Sonne und Lampen. Wandert die Sonne oder trägt die Figur ein Licht (Fahrplan 4.1), dieselben Werte in AO schreiben: Das trifft nur das Umgebungslicht.
	ALBEDO *= abs(side.x) > 0.5 ? 0.74 : abs(side.z) > 0.5 ? 0.90 : 1.0;
	NORMAL_MAP = vec3(relief.rg, 1.0);
	ROUGHNESS = relief.b;
	SPECULAR = 0.3;
}
