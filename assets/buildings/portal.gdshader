shader_type spatial;
// Das Licht des Großen Portals (Knoten "light" in great_portal.glb): der Wirbel im Ring und die Kristalle, in klaren Farbfeldern wie die Fackel
// (flame.gdshader). Aus sind die Kristalle dunkel, und der Wirbel ist zu einem Punkt geschrumpft. Beim Einschalten geht er von der Mitte her auf.
// Seine Arme stehen im Modell etwas vor der Scheibe. Alles dreht sich im Uhrzeigersinn: So zieht es nach innen.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float open = 0.0; // 1 = der Wirbel füllt den Ring
uniform float power = 0.0; // so hell leuchtet alles, 1 = ruhig

const vec2 MIDDLE = vec2(0.0, 2.72); // des Rings
const float REACH = 2.6; // so weit ist er überall noch vor dem Stein oder dahinter
const vec3 FIELDS[5] = {vec3(0.010, 0.036, 0.171), vec3(0.016, 0.116, 0.527), vec3(0.031, 0.319, 0.913), vec3(0.171, 0.708, 1.0), vec3(0.788, 0.973, 1.0)}; // #1a3573 bis #e4fcff
const vec4 STEPS = vec4(0.22, 0.42, 0.62, 0.84); // ab dieser Helligkeit die nächste Farbe
const float ARM = 0.18; // so viel heller sind die Arme
const vec3 DARK = vec3(0.10, 0.14, 0.22); // Kristall ohne Licht

varying vec3 place;
varying vec2 here; // im Wirbel, 1 = am Rand
varying flat float whirl; // 0 = Kristall, 1 = Scheibe, 2 = Arm

void vertex() {
	vec2 off = VERTEX.xy - MIDDLE;
	float far = length(off);
	whirl = 0.0;
	if (far < 1.0 || (abs(VERTEX.z) < 0.12 && (far < 2.89 || (abs(VERTEX.x) < 3.0 && VERTEX.y < 2.6)))) { // hier steht im Modell kein Kristall
		whirl = abs(VERTEX.z) < 0.03 ? 1.0 : 2.0;
		if (whirl > 1.5) {
			float turn = atan(off.y, off.x) - TIME * PI / 6.0;
			off = vec2(cos(turn), sin(turn)) * min(far, REACH - 0.05);
		}
		VERTEX.xy = MIDDLE + off * open;
	}
	here = off / REACH;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	FOG = haze(place - CAMERA_POSITION_WORLD);
	if (whirl < 0.5) {
		vec3 paint = texture(painting, UV).rgb;
		ALBEDO = by_night(paint * mix(DARK, vec3(1.0), min(power, 1.0)));
		EMISSION = paint * power;
		AO = skylight(place);
	} else {
		float far = length(here);
		float angle = atan(here.y, here.x);
		float turn = log(far + 0.06);
		float heat = 0.94 - 0.88 * far + 0.17 * sin(angle * 2.0 + turn * 4.0 + TIME * 1.3) + 0.08 * sin(angle * 5.0 + turn * 7.0 + TIME * 2.1)
			+ 0.30 * smoothstep(0.72, 1.0, far) // am Stein glüht es wieder auf
			+ ARM * (whirl - 1.0);
		float soft = max(fwidth(heat), 0.005);
		ALBEDO = vec3(0.0);
		EMISSION = FIELDS[0];
		for (int i = 0; i < 4; i++) {
			EMISSION = mix(EMISSION, FIELDS[i + 1], smoothstep(-soft, soft, heat - STEPS[i]));
		}
		EMISSION *= power;
	}
}
