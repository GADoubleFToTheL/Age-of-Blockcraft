shader_type sky;
// Himmel mit Sonne, Mond, Sternen und ziehenden Wolken. Alle Werte stellt Daylight aus data/daylight.json, auch den Zug der Wolken.
#include "res://assets/sky/haze.gdshaderinc"

uniform vec3 light : source_color;
uniform float night;
uniform vec3 moon; // Richtung zum Mond
uniform sampler2D moon_face : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = clear_sky(EYEDIR);

	vec4 cloud = clouds(EYEDIR);
	float cover = cloud.a;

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

	COLOR = mix(COLOR, cloud.rgb, cover);
}
