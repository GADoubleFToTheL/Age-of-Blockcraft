shader_type spatial;
render_mode skip_vertex_transform;
// Splitter: Den ganzen Flug rechnet die Grafikkarte, das Programm sagt nur, wo, wohin und wann er losfliegt (Effects._throw).
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
const float GRAVITY = 16.0;
const float PIECE = 0.25; // so viel vom Bild des Blocks zeigt eine Seite
uniform float now; // Uhr der Effekte, steht im Esc-Menü
uniform sampler2DArray pictures : source_color, filter_linear_mipmap, repeat_disable; // Bilder der Blöcke, Feld 0 ist weiß
varying vec3 place;
varying flat float picture;
varying float tail; // 0 = Spitze eines Funkens, 1 = sein Ende: Dort ist er dünn und schon abgekühlt

void vertex() {
	float age = now - MODEL_MATRIX[1].z;
	float life = MODEL_MATRIX[1].y;
	float up = INSTANCE_CUSTOM.y;
	float air = clamp(age, 0.0, (up + sqrt(up * up + 2.0 * GRAVITY * MODEL_MATRIX[2].z)) / GRAVITY); // danach liegt er
	float size = MODEL_MATRIX[0].x * (age < 0.0 ? 0.0 : 1.0 - smoothstep(0.7 * life, life, age));
	vec2 number = vec2(float(INSTANCE_ID % 7), float(INSTANCE_ID % 5));
	vec2 turn = air * vec2(9.0, 7.0) + number;
	mat3 spin = mat3(vec3(cos(turn.x), 0.0, -sin(turn.x)), vec3(0.0, 1.0, 0.0), vec3(sin(turn.x), 0.0, cos(turn.x)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(turn.y), sin(turn.y)), vec3(0.0, -sin(turn.y), cos(turn.y)));
	place = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * air - vec3(0.0, 0.5 * GRAVITY * air * air, 0.0);
	size *= smoothstep(0.3, 1.2, -(VIEW_MATRIX * vec4(place, 1.0)).z); // dicht vor dem Auge füllte er blitzartig das Bild
	float slim = MODEL_MATRIX[0].z; // 0 = Würfel, 1 = Span, 2 = Funke: Der zeigt dorthin, wohin er fliegt
	if (slim > 1.5) {
		vec3 way = normalize(INSTANCE_CUSTOM.xyz - vec3(0.0, GRAVITY * air, 0.0));
		vec3 across = normalize(cross(way, vec3(0.31, 0.12, 0.94)));
		spin = mat3(across, way, cross(across, way));
	}
	tail = slim > 1.5 ? 0.5 - VERTEX.y : 0.0;
	float thick = slim > 1.5 ? 0.075 * (1.0 - tail) + 0.01 : 1.0 - slim * (0.55 + 0.4 * (VERTEX.y + 0.5)); // ein Span läuft spitz zu
	place += spin * (VERTEX * vec3(thick, 1.0, thick)) * size;
	picture = MODEL_MATRIX[0].y;
	UV = 0.5 + PIECE * ((abs(NORMAL.y) > 0.5 ? VERTEX.xz : abs(NORMAL.x) > 0.5 ? VERTEX.zy : VERTEX.xy) + number * vec2(0.3, 0.45) - 0.9); // eher aus der Mitte: Dort liegt das Erz
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(spin * NORMAL, 0.0)).xyz;
}

void fragment() {
	ALBEDO = block_by_night(COLOR.rgb * texture(pictures, vec3(UV, picture)).rgb);
	EMISSION = COLOR.rgb * COLOR.a * mix(vec3(2.0), vec3(1.6, 0.45, 0.08), smoothstep(0.1, 0.8, tail)) // Funken glühen …
		+ COLOR.a * smoothstep(0.3, 0.0, tail) * step(0.001, tail); // … und sind vorn weiß
	AO = skylight(place);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
