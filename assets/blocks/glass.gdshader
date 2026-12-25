shader_type spatial;
render_mode depth_draw_never;
// Fensterglas: Holzrahmen und Blei decken ganz, die Scheiben lassen durchsehen. Je schräger man schaut, desto mehr spiegelt sich der Himmel darin.
// Anders als das Wasser nimmt es Schatten an: Sonst leuchten die Rahmen abends auch von innen.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"

global uniform vec3 sky_top : source_color;
global uniform vec3 sky_horizon : source_color;
uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec4 paint = texture(painting, UV);
	float pane = 1.0 - smoothstep(0.5, 0.9, paint.a);
	float light = skylight(place);
	vec3 look = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float mirror = (0.04 + 0.96 * pow(1.0 - clamp(dot(look, normal), 0.0, 1.0), 5.0)) * pane * 0.8;
	vec3 sky = mix(sky_horizon, sky_top, smoothstep(0.0, 0.6, reflect(-look, normal).y)) * light;
	float full = 1.0 - (1.0 - paint.a) * (1.0 - mirror);
	ALBEDO = by_night(paint.rgb) * map_ground * paint.a * (1.0 - mirror) / full;
	EMISSION = sky * mirror / full;
	FOG = haze(place - CAMERA_POSITION_WORLD);
	ALPHA = full * (1.0 - FOG.a); // ganz im Dunst steht dort der Himmel selbst, wie bei den Blöcken ringsum
	AO = light;
	ROUGHNESS = mix(0.9, 0.12, pane);
	SPECULAR = mix(0.2, 0.5, pane);
}
