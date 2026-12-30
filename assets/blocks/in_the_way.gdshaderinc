// Kartenansicht: Verdeckt ein Baum ein Gebäude, wird er ganz weggelassen. Danach fragen die Shader der Blöcke und der Blattballen.

uniform sampler2D roofs : filter_nearest, repeat_disable; // je Blocksäule Boden und Dach des Gebäudes dort (rot und grün), siehe BlockLibrary.roof_image
uniform sampler2D trees : filter_nearest, repeat_disable; // je 8×8-Feld Mitte des Stamms (rot und grün), Spitze (blau) und halbe Breite (alpha) seines Baums, siehe BlockLibrary.tree_image
uniform vec2 roofs_corner; // Blocksäule des ersten Bildpunkts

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
