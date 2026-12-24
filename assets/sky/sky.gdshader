shader_type sky;
// Himmel mit Sonne, Mond, Sternen und ziehenden Wolken. Alle Werte stellt Daylight aus data/daylight.json, auch den Zug der Wolken.

uniform vec3 top : source_color; // Farbe über uns
uniform vec3 horizon : source_color; // zugleich die Farbe des Dunstes: So bleibt der Rand der Welt unsichtbar
uniform vec3 light : source_color;
uniform vec3 cloud : source_color;
uniform vec3 cloud_shade : source_color;
uniform float night;
uniform vec3 sun; // Richtung zur Sonne
uniform vec3 moon; // Richtung zum Mond
uniform vec2 drift;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable; // rot = Deckung, grün = Licht
uniform sampler2D moon_face : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = mix(horizon, top, 1.0 - pow(1.0 - clamp((up - 0.0175) / 0.75, 0.0, 1.0), 2.2)); // bis 1 Grad genau die Farbe des Dunstes
	float glow = mix(0.40, 0.14, smoothstep(0.17, 0.64, sun.y)); // je tiefer sie steht, desto mehr
	COLOR += light * pow(max(dot(EYEDIR, sun), 0.0), 8.0) * glow * (1.0 - night) * smoothstep(0.02, 0.12, up);
	if (night > 0.4) { // Sterne und Mond stehen still, die Wolken ziehen davor vorbei
		vec3 cell = floor(EYEDIR * 70.0);
		float chance = fract(sin(dot(cell, vec3(12.99, 78.23, 37.72))) * 43758.55);
		cell += 0.32 + 0.36 * fract(chance * vec3(700.0, 1300.0, 2900.0)); // jeder woanders in seiner Zelle, sonst stünden sie in Reihen
		float star = step(chance, 0.035) * clamp(1.0 - 3.2 * distance(EYEDIR * 70.0, cell), 0.0, 1.0);
		COLOR = mix(COLOR, vec3(0.716, 0.831, 1.0), star * smoothstep(0.5, 1.0, night) * smoothstep(0.08, 0.28, up));
		COLOR += light * light * pow(max(dot(EYEDIR, moon), 0.0), 60.0) * 0.12 * night; // Schein um den Mond
		vec3 right = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
		vec2 place = vec2(dot(EYEDIR, right), dot(EYEDIR, cross(moon, right))) / 0.0803; // Durchmesser: 4,6 Grad
		vec4 face = texture(moon_face, place + 0.5) * step(length(place), 0.5) * step(0.0, dot(EYEDIR, moon)); // hinter uns steht kein zweiter
		COLOR = mix(COLOR, face.rgb, face.a * smoothstep(0.4, 0.9, night));
	}
	vec2 at = EYEDIR.xz / (up + 0.15) * 0.35 + drift;
	vec2 picture = textureLod(clouds, at, 2.5 * (1.0 - smoothstep(0.1, 0.5, up))).rg;
	float cover = picture.r * 0.92 * smoothstep(0.07, 0.24, up); // knapp über dem Horizont lägen sie als Streifen
	COLOR = mix(COLOR, mix(cloud_shade, cloud, picture.g), cover);
	float disc = (1.0 - smoothstep(0.039, 0.0415, distance(EYEDIR, sun))) * smoothstep(0.0, 0.02, EYEDIR.y);
	vec3 hot = mix(light * vec3(1.0, 1.0, 0.6), vec3(1.0, 0.93, 0.71), smoothstep(0.3, 0.8, sun.y)); // tief glüht sie: So verwechselt man sie nicht mit dem Mond
	COLOR = mix(COLOR, hot, disc * (1.0 - 0.8 * cover));
}
