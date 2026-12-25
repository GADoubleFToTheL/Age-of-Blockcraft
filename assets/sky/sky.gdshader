shader_type sky;
// Himmel mit Sonne und ziehenden Wolken. Alle Werte stellt Daylight aus data/daylight.json, auch den Zug der Wolken.

uniform vec3 top : source_color; // Farbe über uns
uniform vec3 horizon : source_color; // zugleich die Farbe des Dunstes: So bleibt der Rand der Welt unsichtbar
uniform vec3 light : source_color;
uniform vec3 cloud : source_color;
uniform vec3 cloud_shade : source_color;
uniform float night;
uniform vec3 sun; // Richtung zur Sonne
uniform vec2 drift;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable; // rot = Deckung, grün = Licht

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = mix(horizon, top, 1.0 - pow(1.0 - clamp((up - 0.0175) / 0.75, 0.0, 1.0), 2.2)); // bis 1 Grad genau die Farbe des Dunstes
	float glow = mix(0.40, 0.14, smoothstep(0.17, 0.64, sun.y)); // je tiefer sie steht, desto mehr
	COLOR += light * pow(max(dot(EYEDIR, sun), 0.0), 8.0) * glow * (1.0 - night) * smoothstep(0.02, 0.12, up);
	vec2 at = EYEDIR.xz / (up + 0.15) * 0.35 + drift;
	vec2 picture = textureLod(clouds, at, 2.5 * (1.0 - smoothstep(0.1, 0.5, up))).rg;
	float cover = picture.r * 0.92 * smoothstep(0.07, 0.24, up); // knapp über dem Horizont lägen sie als Streifen
	COLOR = mix(COLOR, mix(cloud_shade, cloud, picture.g), cover);
	float disc = (1.0 - smoothstep(0.039, 0.0415, distance(EYEDIR, sun))) * smoothstep(0.0, 0.02, EYEDIR.y);
	COLOR = mix(COLOR, vec3(1.0, 0.93, 0.71), disc * (1.0 - 0.8 * cover));
}
