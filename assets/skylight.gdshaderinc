// Wie viel Himmelslicht kommt hier an? 1 = draußen, cave_light = tief unter der Erde. Dieselbe Rechnung: SkyMap.openness
global uniform sampler2D sky_map; // je Blocksäule: rot = ab dieser Höhe freier Himmel, grün = Blöcke bis zur nächsten Öffnung, blau = deren Boden, alpha = so hoch ist aufgeschüttet
global uniform vec2 sky_map_corner; // Blocksäule des ersten Bildpunkts
global uniform float cave_light;
global uniform float night_grey;
global uniform vec3 map_ground; // in der Karte nachts das Blau, in dem Boden und Seen liegen, sonst weiß

float skylight(vec3 spot) {
	vec2 at = spot.xz - sky_map_corner;
	ivec2 column = ivec2(floor(at));
	ivec2 last = textureSize(sky_map, 0) - ivec2(2);
	if (column.x < 1 || column.y < 1 || column.x > last.x || column.y > last.y) { return 1.0; }
	vec4 here = texelFetch(sky_map, column, 0);
	if (spot.y >= here.r) { return 1.0; } // draußen bleibt es bei diesem einen Zugriff
	at -= 0.5; // von Mitte zu Mitte überblenden, sonst sähe man jede Säule als Stufe
	ivec2 from = ivec2(floor(at));
	vec2 part = at - floor(at);
	float way = mix(mix(texelFetch(sky_map, from, 0).g, texelFetch(sky_map, from + ivec2(1, 0), 0).g, part.x),
		mix(texelFetch(sky_map, from + ivec2(0, 1), 0).g, texelFetch(sky_map, from + ivec2(1, 1), 0).g, part.x), part.y);
	way += max(here.b - spot.y - way - 1.0, 0.0) * 3.0; // steiler als eine Treppe geht es nicht hinunter: Darunter ist Fels
	return mix(1.0, cave_light, clamp((way - 1.0) / 5.0, 0.0, 1.0));
}

vec3 by_night(vec3 color) { return mix(color, vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), night_grey); } // nachts sieht man weniger Farbe

// Dasselbe für Blöcke: Sand behält seine Wärme, sonst läse man ihn als Schnee
float paleness(vec3 color) { return smoothstep(0.25, 0.55, dot(color, vec3(0.2126, 0.7152, 0.0722))); }
float sandiness(vec3 color) { return 0.7 * paleness(color) * smoothstep(0.0, 0.15, color.r - color.g); }
vec3 block_by_night(vec3 color) { return mix(by_night(color), color, sandiness(color)); }
