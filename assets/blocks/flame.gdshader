shader_type spatial;
render_mode unshaded;
// Die Flamme der Fackel (Fläche 1 in torch.glb) in klaren Farbfeldern: innen und unten heiß, zum Rand und zur Spitze kühler.
// UV.y läuft von 0 (unten) bis 1 (Spitze). Der Takt hängt am Ort in der Welt: So flackert jede Fackel anders, und in der Hand läuft er ohne Sprung mit.
#include "res://assets/sky/haze.gdshaderinc"

uniform float nearer = 1.0; // in der Hand 0.1 wie Models.draw_in_front, sonst steckt sie in der Wand

const vec3 COLORS[5] = {vec3(0.687, 0.065, 0.012), vec3(0.871, 0.181, 0.014), vec3(1.0, 0.407, 0.027), vec3(1.0, 0.761, 0.195), vec3(1.0, 0.922, 0.624)}; // #d8481c bis #fff6cf
const vec4 STEPS = vec4(0.30, 0.52, 0.74, 0.92); // ab dieser Hitze die nächste Farbe

varying float beat;

void vertex() {
	beat = TIME * 7.0 + dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, vec2(2.3, 3.1)) - UV.y * 4.0; // die Wellen laufen nach oben
	VERTEX += vec3(sin(beat) + 0.5 * sin(beat * 2.3), 0.6 * sin(beat * 1.7), cos(beat * 0.8) + 0.4 * sin(beat * 1.9)) * 0.03 * UV.y * UV.y;
	Z_CLIP_SCALE = nearer;
}

void fragment() {
	float heat = 0.30 + 0.95 * max(dot(NORMAL, VIEW), 0.0) - 0.62 * UV.y + 0.05 * sin(beat * 1.3 + UV.x * 12.0);
	float soft = max(fwidth(heat), 0.01);
	ALBEDO = COLORS[0];
	for (int i = 0; i < 4; i++) {
		ALBEDO = mix(ALBEDO, COLORS[i + 1], smoothstep(-soft, soft, heat - STEPS[i]));
	}
	FOG = haze(mat3(INV_VIEW_MATRIX) * VERTEX);
}
