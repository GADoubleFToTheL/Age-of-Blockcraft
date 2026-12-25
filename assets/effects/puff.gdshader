shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled, specular_disabled, depth_draw_never, cull_disabled;
// Staub, Rauch und Feuer: eine gemalte Wolke, die aufgeht, langsamer wird und verschwindet.
// COLOR.a: 0 = Staub, 1 = Feuer, das zu Rauch wird, 2 = heller Ball, der bis zuletzt glüht.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float now;
varying vec3 place;
varying flat float age; // 0 = gerade entstanden, 1 = weg
varying flat float cover;
varying float high; // so viel höher als der Boden, 1 = weit genug

void vertex() {
	float seconds = now - INSTANCE_CUSTOM.w;
	age = clamp(seconds / MODEL_MATRIX[1].y, 0.0, 1.0);
	cover = seconds < 0.0 ? 0.0 : MODEL_MATRIX[2].z * (1.0 - age * age);
	float size = seconds < 0.0 || age >= 1.0 ? 0.0 : MODEL_MATRIX[0].x * mix(0.45, 1.0, sqrt(age));
	float turn = float(INSTANCE_ID) * 2.4;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - exp(-4.0 * max(seconds, 0.0))) / 4.0 + vec3(0.0, 0.35 * max(seconds, 0.0), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz + vec3(corner, 0.0);
	high = (place.y + (mat3(INV_VIEW_MATRIX) * vec3(corner, 0.0)).y - MODEL_MATRIX[0].y) / max(0.35 * size, 0.01);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; // hell wie der Boden, egal von wo man schaut
	UV = (UV + vec2(float(INSTANCE_ID % 2), float(INSTANCE_ID / 2 % 2))) / 2.0;
}

void fragment() {
	vec4 paint = texture(picture, UV);
	paint.rgb *= 2.2; // das Bild ist im Mittel 0,45 hell: So hat die Wolke genau die verlangte Farbe
	float heat = COLOR.a > 1.5 ? 1.0 : COLOR.a * (1.0 - smoothstep(0.12, 0.55, age));
	ALBEDO = by_night(mix(paint.rgb * mix(COLOR.rgb, vec3(0.11, 0.10, 0.095), min(COLOR.a, 1.0)), vec3(0.0), heat));
	EMISSION = paint.rgb * mix(COLOR.rgb, vec3(1.0, 0.80, 0.42), COLOR.a > 1.5 ? 0.6 : 1.0 - smoothstep(0.0, 0.3, age)) * heat * 1.3;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALPHA = paint.a * cover * smoothstep(0.4, 1.6, -VERTEX.z) // dicht vor der Kamera durchsichtig: nie blind im Rauch
		* smoothstep(0.0, 1.0, high) * smoothstep(0.0, 0.6, VERTEX.z - behind.z / behind.w); // zum Boden und zu Wänden hin weich, sonst wie abgeschnitten
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
