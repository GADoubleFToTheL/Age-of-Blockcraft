shader_type sky;
// Himmel mit Sonne und ziehenden Wolken. Alle Werte stellt Daylight aus data/daylight.json, auch den Zug der Wolken.
// Das Wolkenbild trägt Formen statt Farben (tools/malen/himmel.py), das Licht entsteht hier: So liegt die helle Seite immer zur Sonne und der
// dunkle, flache Boden immer unten, egal wohin man schaut.

uniform vec3 top : source_color; // Farbe über uns
uniform vec3 horizon : source_color; // zugleich die Farbe des Dunstes: So bleibt der Rand der Welt unsichtbar
uniform vec3 light : source_color;
uniform vec3 cloud : source_color;
uniform vec3 cloud_shade : source_color;
uniform float night;
uniform vec3 sun; // Richtung zur Sonne
uniform vec2 drift;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable; // rot = Abstand zum Umriss (0.5 = Rand), grün und blau = Neigung der gemalten Fläche

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = mix(horizon, top, 1.0 - pow(1.0 - clamp((up - 0.0175) / 0.75, 0.0, 1.0), 2.2)); // bis 1 Grad genau die Farbe des Dunstes
	float halo = pow(max(dot(EYEDIR, sun), 0.0), 8.0) * (1.0 - night) * smoothstep(0.02, 0.12, up);
	COLOR += light * halo * mix(0.40, 0.14, smoothstep(0.17, 0.64, sun.y)); // je tiefer sie steht, desto mehr

	vec2 here = EYEDIR.xz / (up + 0.5) * 0.7; // die 0.5 wölbt die Wolkendecke: flach darüber gespannt lägen sie am Horizont als Striche
	vec3 picture = textureLod(clouds, here + drift, 1.8 * (1.0 - smoothstep(0.05, 0.45, up))).rgb;
	vec2 tilt = picture.gb * 2.0 - 1.0;
	vec2 high = -here / (length(here) + 0.12); // zum Scheitel: Dort haben sie ihre Köpfe, gegenüber den Boden
	vec2 toward = sun.xz / (max(sun.y, 0.0) + 0.5) * 0.7 - here;
	toward /= length(toward) + 0.25;
	vec3 rough = textureLod(clouds, here + drift, 4.6).rgb; // grobe Bildstufe: ohne die Beulen
	float under = clamp(-dot(rough.gb * 2.0 - 1.0, high) - 0.1, 0.0, 1.0);
	float edge = mix(picture.r, rough.r, min(under * 4.0, 1.0)) * 2.0 - 1.0; // unten der glatte Rand, sonst hängen dort Tropfen
	float inside = 24.0 * edge / (1.25 - abs(edge)) - under * 60.0; // Bildpunkte bis zum Rand, der Boden ist flach abgeschliffen
	float soft = 1.6 + 24.0 * under; // oben klar geschnitten, unten ausgefranst
	float cover = 0.96 * smoothstep(-soft, soft, inside) * smoothstep(0.07, 0.18, up); // unter 4 Grad keine
	float lit = 0.5 + dot(tilt, toward * 0.45 + high * 0.6) - 0.7 * under;
	lit = 0.86 * smoothstep(0.24, 0.86, lit) + 0.14 * smoothstep(0.7, 1.15, lit);
	COLOR = mix(COLOR, mix(cloud_shade, cloud, lit) + light * halo * 0.35 * (1.0 - smoothstep(0.0, 30.0, inside)), cover); // vor der Sonne ein heller Saum

	float disc = (1.0 - smoothstep(0.039, 0.0415, distance(EYEDIR, sun))) * smoothstep(0.0, 0.02, EYEDIR.y);
	COLOR = mix(COLOR, vec3(1.0, 0.93, 0.71), disc * (1.0 - 0.8 * cover));
}
