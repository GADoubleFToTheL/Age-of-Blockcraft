// Große, weiche Farbflecken quer über alle Blöcke, auch für das, was an ihnen wächst: So wiederholt sich nichts sichtbar, und nichts hebt sich als Kästchen ab.
// Dazu das Licht im Laub. Zuerst land.gdshaderinc einbinden.
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

// 0 = kühl und dunkel, 1 = warm und hell. at: Platz in der Welt
float patch_at(vec3 at) {
	return smoothstep(0.25, 0.75, texture(patches, at.xz * 0.009 + at.y * 0.013).r * 0.6 + texture(patches, at.zx * 0.041 - at.y * 0.03).r * 0.4);
}

// So hell ist eine Seite im Umgebungslicht; Sonne und Lampen zeichnen ihre Kanten selbst. Durch Laub scheint der Himmel: Seine Seiten sind heller und einander
// ähnlicher, sonst wäre eine Krone im Schatten eine einzige dunkle Masse und in der Sonne ein Schachbrett. In der Karte bleibt sie dunkel, dort zählen die Häuser
float side_light(vec3 side, int plant) {
	float usual = abs(side.x) > 0.5 ? 0.74 : abs(side.z) > 0.5 ? 0.90 : 1.0;
#ifdef MAP
	if (plant > 0 && side.y < 0.5) { return mix(usual, 1.6, 1.8 * night_grey); } // nachts klafften sonst schwarze Löcher in den Kronen
#else
	if (plant == 1 && abs(side.z) > 0.5) { return 1.25; } // im Schatten der Krone lägen sonst beide Seiten eines Stamms gleich dunkel da, wie ein Brett
	if (plant == 2) { return side.y > 0.5 ? 1.4 : side.y < -0.5 ? 0.85 : 1.3; }
#endif
	return usual;
}

// So weit draußen sucht Laub nach Schatten (LIGHT_VERTEX). Sonst verdunkelt jeder vorstehende Block den daneben, und die Krone zerfällt in ein Schachbrett
const float LEAF_LIGHT = 1.05;
// So viel Sonne scheint von hinten durch (BACKLIGHT)
const vec3 LEAF_GLOW = vec3(0.12);

// Eine Krone ist oben hell und unten dunkel, und jedes Büschel darin auch: So wirkt sie rund. up: -0.5 am Fuß des Büschels bis 0.5
float crown_light(vec3 at, float up) {
#ifdef MAP
	return 1.0;
#else
	ivec2 column = ivec2(floor(at.xz - land_map_corner));
	float high = on_land_map(column) ? smoothstep(3.0, 10.0, at.y - ground_at(column)) : 0.5;
	return mix(0.6, 1.4, high) * (1.0 + 0.3 * up);
#endif
}

// picture: Farbe des Bildes dort. Von den Flecken lebt die Wiese, Stein, Erde und Schnee vertragen nur die Hälfte
vec3 patch_tint(float patch, vec3 picture) {
	float green = smoothstep(0.0, 0.08, picture.g - max(picture.r, picture.b));
	return mix(mix(vec3(0.86, 0.93, 0.98), vec3(1.10, 1.05, 0.94), patch), mix(vec3(0.74, 0.88, 0.86), vec3(1.20, 1.08, 0.82), patch), green);
}
