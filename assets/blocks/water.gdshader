shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Oberfläche der Seen, ein Block tief. Zwei Lagen von water.png wandern gegeneinander: rot und grün kippen die Fläche, blau ist das Lichtnetz auf dem Grund,
// alpha der Schaum am Ufer. Der Himmel spiegelt sich in denselben zwei Farben, die Daylight dem Himmel gibt: So wird das Wasser abends golden, nachts dunkelblau.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
#include "res://assets/land.gdshaderinc"

global uniform vec3 sky_top : source_color;
global uniform vec3 sky_horizon : source_color;
uniform sampler2D painting : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D behind : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.451, 0.722, 0.678);
uniform vec3 deep : source_color = vec3(0.102, 0.302, 0.380);
uniform vec3 foam : source_color = vec3(0.925, 0.949, 0.918);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 one = texture(painting, place.xz * 0.11 + TIME * vec2(0.012, 0.007));
	vec4 two = texture(painting, place.zx * 0.17 - TIME * vec2(0.006, 0.014));
	vec2 tilt = (one.rg + two.gr - 1.0) * 0.32 / (1.0 + 0.07 * length(VERTEX)); // in der Ferne ruhiger, sonst flimmert die Spiegelung
	vec3 normal = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	NORMAL = (VIEW_MATRIX * vec4(normal, 0.0)).xyz;

	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(behind, SCREEN_UV).r, 1.0);
	vec3 floor_view = ground.xyz / ground.w;
	float way = max(0.0, distance(floor_view, VERTEX)); // Weg des Blicks durchs Wasser
	vec3 bottom = (INV_VIEW_MATRIX * vec4(floor_view, 1.0)).xyz;
	float light = skylight(place);

	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; // vom Wasser zum Auge
	// Von oben und nicht ganz nah (Karte, Berg) zählt jeder Block Tiefe mehrfach: Sonst sähe der See dort aus wie nasser Boden.
	float above = smoothstep(5.0, 14.0, length(VERTEX)) * smoothstep(0.25, 0.5, look.y);
	way *= 1.0 + 7.0 * above;

	// Am Ufer liegt ein Schaumsaum, dahinter wird es über anderthalb Blöcke tiefer und dann in weiten Bögen dunkler. Gebaut ist der See überall gleich tief, das tut nur so
	float shore = 9.0; // Blöcke bis zum Land, bis 0,5 genau
	float open = 1.0; // 0,5 am Land, 1 ab zwei Blöcken davor
	float wide = 1.0; // dasselbe über acht Blöcke
	vec2 spot = place.xz - land_map_corner;
	ivec2 column = ivec2(floor(spot));
	float pixel = fwidth(place.x) + fwidth(place.z);
	if (on_land_map(column)) {
		vec2 off = spot - vec2(column) - 0.5;
		vec2 gap = 0.5 - abs(off);
		ivec2 to = ivec2(sign(off));
		if (ground_at(column + ivec2(to.x, 0)) > place.y) { shore = gap.x; }
		if (ground_at(column + ivec2(0, to.y)) > place.y) { shore = min(shore, gap.y); }
		if (ground_at(column + to) > place.y) { shore = min(shore, length(gap)); }
		vec2 area = vec2(textureSize(land_map, 0));
		open = textureLod(land_map, (spot + (one.rg + two.gr - 1.0) * 0.8) / area, 1.6).r;
		wide = textureLod(land_map, spot / area, 3.0).r;
	}
	float shallows = 1.0 - smoothstep(0.5, 0.97, open);
	way *= 1.0 - 0.75 * shallows;
	float cover = 1.0 - exp(-0.55 * way);
	vec3 depth = deep * mix(vec3(1.0), vec3(0.75, 1.05, 1.25), above);
	vec3 paint = mix(shallow, depth, 1.0 - exp(-0.30 * way * mix(0.45, 1.0, smoothstep(0.55, 1.0, wide))));
	vec2 net_at = bottom.xz * 0.16;
	float net = min(texture(painting, net_at + TIME * vec2(0.010, 0.013) + tilt * 0.05).b, texture(painting, net_at.yx * 0.83 - TIME * vec2(0.012, 0.008) + 0.37).b);
	paint += net * vec3(0.85, 1.0, 0.80) * 0.55 * exp(-0.35 * way / (1.0 + 0.6 * above)) * light;

	float flakes = max(one.a, two.a);
	float froth = smoothstep(0.0, 0.3, flakes - 0.40 - way * 1.35) * 0.7;
	float seam = 0.07 + 0.24 * flakes + 0.03 * sin(TIME * 0.8 + place.x * 0.9 + place.z * 0.6);
	froth = max(froth, (1.0 - smoothstep(0.6 * seam, seam + pixel, shore)) * min(1.0, sqrt(seam / pixel)) * 0.85);
	float roll = fract(TIME * 0.08 + 0.25 * sin(place.x * 0.31) + 0.25 * sin(place.z * 0.37)); // kleine Wellen laufen ans Land und verebben dort
	float away = -6.0 * sin(asin(1.0 - 2.0 * open) / 3.0); // rund so viele Blöcke bis zum Land: rechnet die Unschärfe der Bildstufe zurück
	froth = max(froth, (1.0 - smoothstep(0.03, 0.13 + pixel, abs(away - mix(1.9, 0.2, roll)))) * smoothstep(0.1, 0.5, roll) * (1.0 - roll) * 2.0 * smoothstep(0.15, 0.45, flakes) * min(1.0, 0.3 / pixel) * 0.65);
	paint = mix(paint, foam, froth);
	cover = max(cover, froth);

	float mirror = (0.02 + 0.16 * above * (1.0 - exp(-way)) + 0.98 * pow(1.0 - clamp(dot(look, normal), 0.0, 1.0), 5.0)) * (1.0 - 0.7 * froth) * (0.85 - 0.45 * shallows);
	float up = clamp(reflect(-look, normal).y, 0.0, 1.0);
	vec3 sky = mix(sky_horizon, sky_top, 1.0 - pow(1.0 - clamp(up / 0.75, 0.0, 1.0), 2.2)) * light;
	float full = 1.0 - (1.0 - cover) * (1.0 - mirror);
	ALBEDO = by_night(paint) * mix(map_ground, vec3(1.0), 0.6 * net) * cover * (1.0 - mirror) / full; // nachts in der Karte tiefblau wie der Boden, silbern nur die Wellen
	EMISSION = sky * sqrt(map_ground) * mirror / full;
	ALPHA = full;
	AO = light;
	ROUGHNESS = 0.08;
	SPECULAR = 0.35;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
