shader_type spatial;
render_mode skip_vertex_transform, specular_disabled, depth_draw_never, cull_disabled;
// Staub, Rauch und Feuer: eine gemalte Wolke, die aufgeht, langsamer wird und verschwindet.
// COLOR.a: 0 = Staub, 1 = Feuer, das zu Rauch wird, 2 = heller Ball, der bis zuletzt glüht, 3 = statt der Wolke ein Stern aus Zacken: ein Treffer.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float now;
varying vec3 place;
varying flat float age; // 0 = gerade entstanden, 1 = weg
varying flat float cover;
varying flat float soft; // so weit vor einer Wand wird sie schon durchsichtig
varying flat float seed;
varying vec2 spot; // Ort auf dem Stern, 0 = Mitte, 1 = Spitze der längsten Zacke
varying float high; // so viel höher als der Boden, 1 = weit genug

void vertex() {
	float seconds = now - MODEL_MATRIX[1].z;
	age = clamp(seconds / MODEL_MATRIX[1].y, 0.0, 1.0);
	cover = seconds < 0.0 ? 0.0 : MODEL_MATRIX[2].z * (1.0 - age * age);
	float size = seconds < 0.0 || age >= 1.0 ? 0.0 : MODEL_MATRIX[0].x * mix(0.45, 1.0, sqrt(age));
	soft = min(0.6, size);
	seed = float(INSTANCE_ID % 31);
	spot = VERTEX.xy / 0.44;
	float turn = float(INSTANCE_ID) * 2.4;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - exp(-4.0 * max(seconds, 0.0))) / 4.0 + vec3(0.0, 0.35 * max(seconds, 0.0), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz + vec3(corner, 0.0);
	if (COLOR.a > 2.5) { VERTEX *= 1.0 - 0.3 / max(length(VERTEX), 0.6); } // vor dem Getroffenen, sonst steckte die Hälfte in ihm
	high = (place.y + (mat3(INV_VIEW_MATRIX) * vec3(corner, 0.0)).y - MODEL_MATRIX[0].y) / max(0.35 * size, 0.01);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; // hell wie der Boden, egal von wo man schaut
	UV = (UV + vec2(float(INSTANCE_ID % 2), float(INSTANCE_ID / 2 % 2))) / 2.0;
}

// So weit innen (1) oder außen (unter 0) liegt spot in einem Stern mit neun ungleichen Zacken.
float star(vec2 at) {
	float turn = atan(at.y, at.x) / TAU * 9.0;
	float ray = round(turn);
	float tip = mix(0.5, 1.0, fract(sin((mod(ray, 9.0) + seed) * 12.99) * 437.58));
	float side = 1.0 - 2.0 * abs(turn - ray);
	return 1.0 - length(at) / mix(0.24, tip, side * side * side);
}

void fragment() {
	vec4 paint = texture(picture, UV);
	paint.rgb *= 2.2; // das Bild ist im Mittel 0,45 hell: So hat die Wolke genau die verlangte Farbe
	float heat = COLOR.a > 1.5 ? 1.0 : COLOR.a * (1.0 - smoothstep(0.12, 0.55, age));
	ALBEDO = by_night(mix(paint.rgb * mix(COLOR.rgb, vec3(0.11, 0.10, 0.095), min(COLOR.a, 1.0)), vec3(0.0), heat));
	EMISSION = paint.rgb * mix(COLOR.rgb, vec3(1.0, 0.80, 0.42), COLOR.a > 1.5 ? 0.6 : 1.0 - smoothstep(0.0, 0.3, age)) * heat * 1.3;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALPHA = paint.a * cover * smoothstep(0.4, 1.6, -VERTEX.z) // dicht vor der Kamera durchsichtig: nie blind im Rauch
		* smoothstep(0.0, 1.0, high) * smoothstep(0.0, soft, VERTEX.z - behind.z / behind.w); // zum Boden und zu Wänden hin weich, sonst wie abgeschnitten
	if (COLOR.a > 2.5) {
		float inside = star(spot);
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(1.5, 0.5, 0.1), mix(COLOR.rgb * 2.0, vec3(3.0), smoothstep(0.35, 0.75, inside)), smoothstep(0.0, 0.3, inside));
		ALPHA = smoothstep(0.0, 0.08, inside) * cover * smoothstep(0.4, 1.0, -VERTEX.z);
	}
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
