shader_type spatial;
// Oberfläche fertiger Häuser, siehe Models.show_site: das Bild aus der Datei, dazu das Dunkel unter der Erde (eine Werkbank im Stollen).
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0); // Volksfarbe beim Stoff
uniform float glow = 0.0; // 1 = Feuer und Kristalle leuchten von selbst
uniform float window = 0.0; // 1 = Fensterscheibe: Nachts brennt dahinter Licht

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 paint = texture(painting, UV).rgb;
	vec3 own = paint * COLOR.rgb * dye.rgb;
	ALBEDO = mix(by_night(own), own, glow); // was selbst leuchtet, behält nachts seine Farbe
	EMISSION = paint * glow + vec3(1.0, 0.47, 0.13) * window * smoothstep(0.03, 0.3, night_grey);
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = 1.0;
	AO = skylight(place);
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
