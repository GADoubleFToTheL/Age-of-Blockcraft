shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled;
// Splitter: Den ganzen Flug rechnet die Grafikkarte, das Programm sagt nur, wo, wohin und wann er losfliegt (Effects._throw).
#include "res://assets/skylight.gdshaderinc"
const float GRAVITY = 16.0;
uniform float now; // Uhr der Effekte, steht im Esc-Menü
varying vec3 place;

void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	float life = MODEL_MATRIX[1].y;
	float up = INSTANCE_CUSTOM.y;
	float air = clamp(age, 0.0, (up + sqrt(up * up + 2.0 * GRAVITY * MODEL_MATRIX[2].z)) / GRAVITY); // danach liegt er
	float size = MODEL_MATRIX[0].x * (age < 0.0 ? 0.0 : 1.0 - smoothstep(0.7 * life, life, age));
	vec2 turn = air * vec2(9.0, 7.0) + vec2(float(INSTANCE_ID % 7), float(INSTANCE_ID % 5));
	mat3 spin = mat3(vec3(cos(turn.x), 0.0, -sin(turn.x)), vec3(0.0, 1.0, 0.0), vec3(sin(turn.x), 0.0, cos(turn.x)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(turn.y), sin(turn.y)), vec3(0.0, -sin(turn.y), cos(turn.y)));
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * air - vec3(0.0, 0.5 * GRAVITY * air * air, 0.0) + spin * VERTEX * size;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(spin * NORMAL, 0.0)).xyz;
}

void fragment() {
	ALBEDO = by_night(COLOR.rgb);
	EMISSION = COLOR.rgb * COLOR.a * 2.0; // Funken glühen
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
