shader_type sky;
// Himmel mit Sonne, Mond, Sternen und ziehenden Wolken. Alle Werte stellt Daylight aus data/daylight.json, auch den Zug der Wolken.
// Das Wolkenbild trägt Formen statt Farben (tools/malen/himmel.py), das Licht entsteht hier: So liegt die helle Seite immer zur Sonne und der
// dunkle, flache Boden immer unten, egal wohin man schaut.
#include "res://assets/sky/haze.gdshaderinc"

uniform vec3 light : source_color;
uniform vec3 cloud : source_color;
uniform vec3 cloud_shade : source_color;
uniform float night;
uniform vec3 moon; // Richtung zum Mond
uniform vec2 drift;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable; // rot = Abstand zum Umriss (0.5 = Rand), grün und blau = Neigung der gemalten Fläche
uniform sampler2D moon_face : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = clear_sky(EYEDIR);

	vec2 here = EYEDIR.xz / (up + 0.5) * 0.7; // die 0.5 wölbt die Wolkendecke: flach darüber gespannt lägen sie am Horizont als Striche
	vec3 picture = textureLod(clouds, here + drift, 1.8 * (1.0 - smoothstep(0.05, 0.45, up))).rgb;
	vec2 tilt = picture.gb * 2.0 - 1.0;
	vec2 high = -here / (length(here) + 0.12); // zum Scheitel: Dort haben sie ihre Köpfe, gegenüber den Boden
	vec3 lamp = mix(sun_place, moon, smoothstep(0.3, 0.7, night)); // nachts scheint der Mond auf die Wolken
	vec2 toward = lamp.xz / (max(lamp.y, 0.0) + 0.5) * 0.7 - here;
	toward /= length(toward) + 0.25;
	vec3 rough = textureLod(clouds, here + drift, 4.6).rgb; // grobe Bildstufe: ohne die Beulen
	float under = clamp(-dot(rough.gb * 2.0 - 1.0, high) - 0.1, 0.0, 1.0);
	float edge = mix(picture.r, rough.r, min(under * 4.0, 1.0)) * 2.0 - 1.0; // unten der glatte Rand, sonst hängen dort Tropfen
	float inside = 24.0 * edge / (1.25 - abs(edge)) - under * 60.0; // Bildpunkte bis zum Rand, der Boden ist flach abgeschliffen
	float soft = 1.6 + 24.0 * under; // oben klar geschnitten, unten ausgefranst
	float cover = smoothstep(-soft, soft, inside) * smoothstep(0.07, 0.18, up); // unter 4 Grad keine
	float lit = 0.5 + dot(tilt, toward * 0.45 + high * 0.6) - 0.7 * under;
	lit = 0.86 * smoothstep(0.24, 0.86, lit) + 0.14 * smoothstep(0.7, 1.15, lit);

	float off = distance(EYEDIR, sun_place);
	float size = 0.030 + 0.022 * sun_glow_size; // mittags klein, morgens und abends groß
	float disc = smoothstep(size * 1.15, size * 0.7, off) * smoothstep(0.0, 0.02, EYEDIR.y) * (1.0 - smoothstep(0.0, 0.4, cover));
	COLOR = mix(COLOR, mix(vec3(1.0), sun_core, smoothstep(0.0, size, off)), disc); // innen weiß vor Hitze
	if (night > 0.4) { // Sterne und Mond stehen still, die Wolken ziehen davor vorbei
		float shown = smoothstep(0.4, 0.9, night);
		vec3 spot = EYEDIR * 70.0;
		vec3 cell = floor(spot);
		vec3 mixed = fract(cell * vec3(0.1031, 0.1030, 0.0973));
		mixed += dot(mixed, mixed.yxz + 33.33);
		vec3 chance = fract((mixed.xxy + mixed.yxx) * mixed.zyx); // sin() statt dessen gäbe Reihen
		float power = chance.x / 0.045; // in den meisten Zellen über 1: Dort steht keiner
		float star = step(power, 1.0) * clamp(1.0 - 3.2 * distance(spot, cell + 0.32 + 0.36 * vec3(power, chance.yz)), 0.0, 1.0);
		star *= (0.25 + 0.75 * power * power * power) * smoothstep(0.5, 1.0, night) * smoothstep(0.08, 0.28, up); // wenige helle, viele schwache
		COLOR = mix(COLOR, vec3(0.716, 0.831, 1.0), star * (1.0 - smoothstep(0.0, 0.4, cover)));
		float away = distance(EYEDIR, moon);
		COLOR += light * light * (0.16 * fall(away, 0.2) + 0.30 * fall(away, 0.06)) * shown; // sein Hof
		vec3 right = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
		vec2 place = vec2(dot(EYEDIR, right), dot(EYEDIR, cross(moon, right))) / 0.0803; // Durchmesser: 4,6 Grad
		vec4 face = texture(moon_face, place + 0.5) * step(length(place), 0.5) * step(0.0, dot(EYEDIR, moon)); // hinter uns steht kein zweiter
		COLOR = mix(COLOR, face.rgb, face.a * shown);
	}

	vec3 paint = mix(cloud_shade, cloud, lit);
	paint = mix(paint, sun_glow.rgb, sun_glow.a * 0.5 * fall(off, sun_glow_size)); // im Schein nimmt die ganze Wolke seine Farbe an …
	paint = mix(paint, sun_core, sun_glow.a * fall(off, 0.2) * (1.0 - smoothstep(0.0, 26.0, inside))); // … und dicht vor der Sonne glüht ihr Rand
	COLOR = mix(COLOR, paint, cover);
}
