// Der Himmel ohne Sonnenscheibe, Mond und Sterne: Verlauf, Schein der Sonne und Wolken. Zugleich die Farbe des Dunstes: Was ganz darin steht, hat zu
// jeder Tageszeit genau die Farbe des Himmels dahinter. Alle Werte stellt Daylight aus data/daylight.json, die Farben schon linear: „source_color“ hat
// bei globalen Werten keine Wirkung.
global uniform vec3 sky_high; // Farbe über uns
global uniform vec3 sky_low; // Farbe am Horizont und darunter
global uniform vec3 sun_place; // Richtung zur Sonne
global uniform vec3 sun_core; // Farbe ihres Kerns
global uniform vec4 sun_glow; // Farbe des Scheins um sie, a = so stark
global uniform float sun_glow_size; // so weit reicht er: 0.2 = 12 Grad
global uniform vec2 haze_range; // Blöcke von der Kamera, von der ersten Trübung bis ganz im Dunst
global uniform sampler2D cloud_map; // rot = Abstand zum Umriss (0.5 = Rand), grün und blau = Neigung der gemalten Fläche
global uniform vec2 cloud_drift;
global uniform vec3 cloud_light;
global uniform vec3 cloud_shade;
global uniform vec3 cloud_lamp; // Richtung zu Sonne oder Mond, je nachdem, wer sie beleuchtet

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

// Die Wolken in dieser Richtung, a = so dicht. Das Wolkenbild trägt Formen statt Farben (tools/malen/himmel.py), das Licht entsteht hier: So liegt die helle
// Seite immer zur Sonne und der dunkle, flache Boden immer unten, egal wohin man schaut.
vec4 clouds(vec3 look) {
	float up = clamp(look.y, 0.0, 1.0);
	vec2 here = look.xz / (up + 0.5) * 0.7; // die 0.5 wölbt die Wolkendecke: flach darüber gespannt lägen sie am Horizont als Striche
	vec3 picture = textureLod(cloud_map, here + cloud_drift, 1.8 * (1.0 - smoothstep(0.05, 0.45, up))).rgb;
	vec2 tilt = picture.gb * 2.0 - 1.0;
	vec2 high = -here / (length(here) + 0.12); // zum Scheitel: Dort haben sie ihre Köpfe, gegenüber den Boden
	vec2 toward = cloud_lamp.xz / (max(cloud_lamp.y, 0.0) + 0.5) * 0.7 - here;
	toward /= length(toward) + 0.25;
	vec3 rough = textureLod(cloud_map, here + cloud_drift, 4.6).rgb; // grobe Bildstufe: ohne die Beulen
	float under = clamp(-dot(rough.gb * 2.0 - 1.0, high) - 0.1, 0.0, 1.0);
	float edge = mix(picture.r, rough.r, min(under * 4.0, 1.0)) * 2.0 - 1.0; // unten der glatte Rand, sonst hängen dort Tropfen
	float inside = 24.0 * edge / (1.25 - abs(edge)) - under * 60.0; // Bildpunkte bis zum Rand, der Boden ist flach abgeschliffen
	float soft = 1.6 + 24.0 * under; // oben klar geschnitten, unten ausgefranst
	float cover = smoothstep(-soft, soft, inside) * smoothstep(0.07, 0.18, up); // unter 4 Grad keine
	float lit = 0.5 + dot(tilt, toward * 0.45 + high * 0.6) - 0.7 * under;
	lit = 0.86 * smoothstep(0.24, 0.86, lit) + 0.14 * smoothstep(0.7, 1.15, lit);
	float off = distance(look, sun_place);
	vec3 paint = mix(cloud_shade, cloud_light, lit);
	paint = mix(paint, sun_glow.rgb, sun_glow.a * 0.5 * fall(off, sun_glow_size)); // im Schein nimmt die ganze Wolke seine Farbe an …
	paint = mix(paint, sun_core, sun_glow.a * fall(off, 0.2) * (1.0 - smoothstep(0.0, 26.0, inside))); // … und dicht vor der Sonne glüht ihr Rand
	return vec4(paint, cover);
}

// Für FOG. way: von der Kamera hierher
vec4 haze(vec3 way) {
	float far = length(way);
	float part = smoothstep(haze_range.x, haze_range.y, far);
	if (part == 0.0) { return vec4(0.0); }
	vec3 look = way / far;
	vec3 color = clear_sky(look);
	if (look.y > 0.07) { // ohne Wolken stünden ferne Bäume als blaue Löcher darin
		vec4 cloud = clouds(look);
		color = mix(color, cloud.rgb, cloud.a);
	}
	return vec4(color, part);
}
