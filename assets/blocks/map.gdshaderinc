// Kartenansicht (BlockLibrary.set_map_view), für die Shader der Blöcke und der Blattballen. Zwei Dinge sind dort anders: Verdeckt ein Baum ein Gebäude, fehlt er
// ganz, und nachts liegt der Boden samt den Kronen im Blau. Braucht skylight.gdshaderinc.

uniform sampler2D roofs : filter_nearest, repeat_disable; // je Blocksäule Boden und Dach des Gebäudes dort (rot und grün), siehe BlockLibrary.roof_image
uniform sampler2D trees : filter_nearest, repeat_disable; // je 8×8-Feld Mitte des Stamms (rot und grün), Spitze (blau) und halbe Breite (alpha) seines Baums, siehe BlockLibrary.tree_image
uniform vec2 roofs_corner; // Blocksäule des ersten Bildpunkts
global uniform float map_lamp; // so viel heller als nachts steht die Karte in der Dämmerung

varying vec3 ground; // das Blau an dieser Stelle, setzt fragment()
varying vec2 tree_by_night; // rechts: 1 = Stamm oder Laub bei Nacht, oben: 1 = dort eine Oberseite, setzt fragment() mit tree_light()

vec2 tree_light(vec3 side) { return vec2(smoothstep(0.42, 0.55, night_grey), step(0.5, side.y)); } // erst wenn der Mond scheint: Unter der tiefen Abendsonne glühten die Kronen

// cube: Mitte eines Blocks von Stamm oder Krone, eye: die Kamera. Entschieden wird je Baum: Er ist ganz da oder ganz weg, auch sein Schatten. Je Bildpunkt blieben Fetzen und Stummel stehen
bool in_the_way(vec3 cube, vec3 eye) {
	vec2 area = vec2(textureSize(roofs, 0));
	vec4 tree = textureLod(trees, (cube.xz - roofs_corner) / area, 0.0);
	vec3 top = tree.rbg;
	vec2 off = abs(cube.xz - top.xz);
	if (max(off.x, off.y) < tree.a && cube.y < top.y) { // sonst hat ihn jemand gesetzt
		vec3 line = top - eye;
		float far = length(line.xz);
		for (int i = 0; i < 66; i++) { // drei Spuren so breit wie die Krone, 30 Blöcke weit: So weit steht der höchste Baum am oberen Bildrand höchstens vor dem Boden dahinter
			vec3 aside = vec3(-line.z, 0.0, line.x) / far * (tree.a - 0.1) * float(i % 3 - 1);
			float behind = float(i / 3) * 1.5 - 1.5;
			vec2 spot = (top + aside + (line + aside) * behind / far).xz;
			vec2 roof = textureLod(roofs, (spot - roofs_corner) / area, 0.0).rg;
			if (roof.g > roof.r && roof.r < top.y + line.y / far * max(behind - 2.0, 0.0)) {
				return true;
			}
		}
	}
	return false;
}

// Sand und Schnee nehmen nur wenig davon an und liegen silbern im Mondlicht: Blau sähen sie aus wie Wasser, und Leute davor fielen nicht auf
vec3 blue_of(vec3 paint) {
	vec3 silver = pow(map_ground, vec3(0.3));
	vec3 warm = mix(vec3(1.0), vec3(1.5, 1.0, 0.5), smoothstep(0.42, 0.55, night_grey)) * (1.0 - 0.45 * smoothstep(0.1, 0.4, night_grey)); // grau läse man Sand als Schnee, in der Dämmerung färbt ihn schon die Sonne
	silver = mix(silver, dot(silver, vec3(0.2126, 0.7152, 0.0722)) * warm, sandiness(paint));
	return mix(map_ground, silver, paleness(paint));
}

// Das Blau liegt satt im Schatten. Im Mondlicht ist das Gras noch zu ahnen, und im Schein der Lampen hat der Boden seine eigenen Farben: So sind Häuser und
// Fackeln warme Inseln in der Nacht
void light() {
	vec3 own = LIGHT_IS_DIRECTIONAL ? sqrt(ground) : pow(ground, vec3(1.25)) * map_lamp;
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { // im eigenen Schatten wäre eine Krone ein schwarzes Loch in der Wiese und oben so hell wie diese
		lit = mix(lit, mix(0.56 + 0.25 * dot(NORMAL, LIGHT), 1.0, tree_by_night.y), tree_by_night.x);
	}
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI / own;
}
