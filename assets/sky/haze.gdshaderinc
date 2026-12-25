// Der klare Himmel: Verlauf und Schein der Sonne, noch ohne Sonnenscheibe, Wolken, Mond und Sterne. Zugleich die Farbe des Dunstes: Was ganz
// darin steht, hat zu jeder Tageszeit genau die Farbe des Himmels dahinter. Alle Werte stellt Daylight aus data/daylight.json, die Farben schon
// linear: „source_color“ hat bei globalen Werten keine Wirkung.
global uniform vec3 sky_high; // Farbe über uns
global uniform vec3 sky_low; // Farbe am Horizont und darunter
global uniform vec3 sun_place; // Richtung zur Sonne
global uniform vec3 sun_core; // Farbe ihres Kerns
global uniform vec4 sun_glow; // Farbe des Scheins um sie, a = so stark
global uniform float sun_glow_size; // so weit reicht er: 0.2 = 12 Grad
global uniform vec2 haze_range; // Blöcke von der Kamera, von der ersten Trübung bis ganz im Dunst

// 1 in der Mitte, 0.25 bei size, weit draußen fast nichts
float fall(float off, float size) {
	float part = 1.0 + off * off / (size * size);
	return 1.0 / (part * part);
}

vec3 clear_sky(vec3 look) {
	float up = clamp(look.y, 0.0, 1.0);
	vec3 color = mix(sky_low, sky_high, 1.0 - pow(1.0 - clamp((up - 0.0175) / 0.75, 0.0, 1.0), 2.2)); // bis 1 Grad genau die Farbe des Horizonts
	float off = distance(look, sun_place);
	float above = sun_glow.a * smoothstep(-0.14, 0.02, look.y); // unten kein Schein: Der Dunst der übrigen Dinge hat nur eine Farbe
	color = mix(color, sun_glow.rgb, above * fall(off, sun_glow_size));
	return mix(color, sun_core, min(above * 1.6, 1.0) * fall(off, 0.07)); // dicht um die Scheibe gleißt es
}

// Für FOG. way: von der Kamera hierher
vec4 haze(vec3 way) {
	float far = length(way);
	float part = smoothstep(haze_range.x, haze_range.y, far);
	return part == 0.0 ? vec4(0.0) : vec4(clear_sky(way / far), part);
}
