shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled, depth_draw_always;
// Gras, Blumen, Pilze und Steinchen: kleine Modelle im Block-Netz, alle mit einem Bild (plants.png). Jede Pflanze dreht sich zufällig um die Mitte ihrer Zelle,
// damit sie nicht in Reihen stehen, und wiegt sich im Wind. Von 48 bis 60 Blöcken und dicht vor der Kamera schrumpft sie weg, in der Karte fehlt sie.
// Dazu die Blattballen, die an den Kronen über die Kanten der Laub-Blöcke hinausstehen (BlockLibrary._leafy).
// Sie zählt als durchsichtig (ALPHA), obwohl sie es nicht ist: So wirft sie keinen Schatten und Godot rechnet jede Ecke einmal statt bis zu sechsmal.
#include "res://assets/skylight.gdshaderinc"
#include "res://assets/sky/haze.gdshaderinc"
#include "res://assets/land.gdshaderinc"
#include "res://assets/blocks/patches.gdshaderinc"

uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool bare = false; // siehe BlockLibrary.set_twigs
uniform sampler2D tracks : filter_nearest, repeat_disable, hint_default_black; // je Blocksäule, wie ausgetreten sie ist, siehe WornGround
uniform vec2 tracks_corner; // Blocksäule des ersten Bildpunkts
#ifdef MAP // Kartenansicht
#include "res://assets/blocks/map.gdshaderinc"
#endif

varying vec3 place;
varying float patch; // Farbfleck, in dem sie steht
varying float shade; // wie hell das Umgebungslicht ist: an einem Blattballen etwa wie auf dieser Seite des Würfels
varying vec3 leaf; // bei einem Blattballen: wohin seine Seite des Würfels schaut

void vertex() {
	shade = 1.0;
	leaf = vec3(0.0);
	if (UV.x > 3.5) { // ein Blattballen an einer Krone, je Seite des Laub-Blocks eine Fläche
		bool upright = UV.x > 7.5; // Schnee bleibt oben, alles andere liegt beliebig gedreht: So sieht man keine Wiederholung
		UV.x -= upright ? 8.0 : 4.0;
		vec3 side = NORMAL;
		leaf = side;
		vec3 middle = floor(VERTEX + TANGENT * 1.198) + 0.5; // des Laub-Blocks, die Tangente zeigt dorthin
		vec3 luck = fract(sin(dot(middle + side * 0.31, vec3(12.9898, 78.233, 37.719))) * vec3(43758.5453, 22578.1459, 19642.3490));
		float turn = (upright ? (luck.x - 0.5) * 0.3 : luck.x * TAU) + sin(TIME * (1.1 + luck.y) + luck.z * TAU) * 0.03;
		vec3 to_eye = CAMERA_POSITION_WORLD - middle;
		float seen = dot(normalize(to_eye - side * 0.5), side); // wie steil man auf seine Fläche schaut
		float open = smoothstep(0.05, 0.30, seen); // von der Kante gesehen wäre er ein schwebender Strich, von hinten blitzte er hell neben der Schattenseite hervor
#ifdef MAP
		float far = in_the_way(middle, CAMERA_POSITION_WORLD) ? 1.0 : 0.0; // von oben sieht man die Kronen auch von weitem
#else
		float far = smoothstep(72.0, 88.0, length(to_eye)); // in der Ferne zieht er sich in den Würfel zurück
#endif
		vec3 at = VERTEX - middle - side * 0.5;
		at = at * cos(turn) + cross(side, at) * sin(turn);
		at = at * mix(0.6, 1.0, open) * (1.0 - 0.4 * far) + (luck.zxy - 0.5) * 0.14;
		at -= side * dot(at, side);
		at += side * mix(-0.02, 0.03 + 0.12 * luck.y, smoothstep(0.05, 0.30, seen)) * (1.0 + (luck.z * 2.0 - 1.0) * 0.85 * (at.x + at.y + at.z)); // verschieden hoch und schief, sonst schneiden sich Nachbarn in einer geraden Linie; von der Kante und von hinten steckt er im Würfel
		place = far < 1.0 && !bare ? middle + side * (0.5 - 0.16 * far) + at : vec3(0.0);
		NORMAL = normalize(side + vec3(0.0, 0.12, 0.0) + (luck - 0.5) * 0.18);
		patch = patch_at(middle);
		shade = side_light(side, 2) * crown_light(middle, abs(side.y) > 0.5 ? 0.0 : at.y) * (0.94 + 0.12 * luck.y); // mehr Zufall wären wieder Kästchen
	} else {
		vec3 cell = floor(VERTEX + vec3(0.0, 0.02, 0.0)); // Pflanzen stehen auf dem Boden ihrer Zelle, nie auf deren Rand
		vec3 at = VERTEX - cell - vec3(0.5, 0.0, 0.5);
		float luck = fract(sin(dot(cell.xz, vec2(12.9898, 78.233))) * 43758.5453);
		float turn = luck * TAU;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		at.xz = spin * at.xz;
		NORMAL.xz = spin * NORMAL.xz; // Halme zeigen nach oben und sind so hell wie der Boden darunter, Busch und Findling haben echte Flächen
		at *= (0.88 + 0.24 * fract(luck * 7.31)) * (UV.x > 1.5 ? 1.35 : 1.0); // der Schatten am Fuß ragt über Stein und Busch hinaus
		vec2 wind = vec2(sin(TIME * 1.7 + cell.x * 0.7 + cell.z * 0.4), cos(TIME * 1.3 + cell.z * 0.8 - cell.x * 0.3)) * (UV.y < 0.5 ? 0.07 : 0.0); // untere Hälfte des Bilds: Stein und Holz stehen still
		at.xz += wind * at.y * at.y;
		if (UV.y < 0.5) {
			at.y *= 1.0 - 0.55 * smoothstep(0.3, 0.8, textureLod(tracks, (cell.xz + 0.5 - tracks_corner) / vec2(textureSize(tracks, 0)), 0.0).r); // niedergetreten
		}
#ifdef MAP
		at = vec3(0.0); // von so weit oben flimmerten sie nur
#else
		float away = distance(CAMERA_POSITION_WORLD, cell + vec3(0.5, 0.3, 0.5));
		at *= smoothstep(0.35, 0.95, away) - smoothstep(48.0, 60.0, away); // dicht vor der Kamera deckte ein Halm das halbe Bild zu
#endif
		place = cell + vec3(0.5, 0.0, 0.5) + at;
		patch = patch_at(cell);
	}
	VERTEX = place;
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL; // beide Seiten eines Blatts sind gleich hell
	if (UV.x > 1.5) { // liegt neben dem Bild: weicher Schatten am Fuß von Busch, Findling und Stumpf
		ALBEDO = vec3(0.0);
		ALPHA = 0.5 * (1.0 - smoothstep(0.45, 1.0, 2.0 * distance(UV, vec2(2.5, 0.5))));
	} else {
		vec4 paint = texture(painting, UV);
		vec3 color = paint.rgb * patch_tint(patch, paint.rgb);
#ifdef MAP
		ground = blue_of(color);
		tree_by_night = tree_light(leaf);
		ALBEDO = block_by_night(color) * ground;
#else
		ALBEDO = by_night(color);
#endif
		ALPHA = clamp((paint.a - 0.5) / max(fwidth(paint.a), 0.01) + 0.5, 0.0, 1.0); // Löcher hat nur das Laub, sein Rand bleibt auch von nahem scharf
		if (ALPHA < 0.5) { // sonst scheint am Rand eines Blatts der Himmel durch, obwohl dahinter noch eins liegt
			discard;
		}
	}
	if (dot(leaf, leaf) > 0.5) {
		LIGHT_VERTEX += mat3(VIEW_MATRIX) * leaf * LEAF_LIGHT;
		BACKLIGHT = LEAF_GLOW;
	}
	AO = shade * skylight(place);
	ROUGHNESS = 1.0;
	FOG = haze(place - CAMERA_POSITION_WORLD);
}
