class_name Daylight
extends Node
## Die Uhr der Welt: stellt Sonne, Mond, Umgebungslicht, Dunst und Himmel nach der Tageszeit. Alle Werte stehen in data/daylight.json.
## Wo es dunkel ist, gibt sie der Figur Licht mit.

const STEP: float = 0.1  ## Grad: So weit rückt die Sonne auf einmal, sonst flimmern die Schattenkanten
const SKY_STEPS: float = 10000.0  ## so oft am Tag (elfmal je Sekunde) bekommt der Himmel neue Werte: Nach jedem Mal rechnet Godot auch sein Spiegelbild neu
const FADE: float = 0.6  ## Sekunden, in denen die Lampe der Figur auf- oder abblendet
const LIT: float = 0.78  ## So viel vom Land liegt in Sonne oder Mond (zwei Kartenbilder: 0,64 und 0,78; der höhere Wert, sonst fiele eine freie Wiese in der Dämmerung zu tief)
const LOW: float = 30.0  ## Grad: Steht sie tiefer, liegt immer mehr davon in langen Schatten
const LAMP := Vector3(0.3, 0.2, 0.3)  ## Platz der Lampe vom Kopf aus: hinter der Schulter steckt sie nie in der Wand
const HAND_LAYER: int = 2  ## Ebene von allem, was man in der Ich-Sicht in der Hand hält
const HAND_LIGHT: float = 0.5  ## So viel vom Licht der Lampe bekommt es, wie der Boden ein paar Blöcke weiter: Ganz nah davor wäre es nachts heller als am Tag
const MAP_LAMP := Vector3(0.0, 3.0, 0.3)  ## … und in der Karte: hoch darüber, sonst glühen Helm und Schultern weiß

var time: float = 0.0  ## Anteil des Tages, 0 = Morgen
var night: float = 0.0  ## 0 = Tag, 0.5 = Dämmerung, 1 = Nacht
var lamps: float = 0.0  ## So hell sind Laternen, Feuer und Fackeln, 1 = wie nachts: Am Tag aus, abends heller als nachts, sonst sähe man sie neben dem Abendlicht nicht

var _data: Dictionary
var _sun: DirectionalLight3D
var _environment: Environment
var _held: bool = false
var _sky_step: int = -1
var _drift: Vector2  ## so weit sind die Wolken gezogen, 1 = ein ganzes Bild
var _sky_map: SkyMap
var _lamp: OmniLight3D
var _hand_lamp: OmniLight3D  ## dieselbe Lampe nur für die Hand der Ich-Sicht
var _eyes: Camera3D  ## Kamera der Figur: im Kopf oder weiter hinten
var _dark: float = 0.0  ## 0 = freier Himmel bei Tag, 1 = Nacht oder tief unter der Erde
var _glow: float = 0.0  ## So weit ist die Lampe an: bei Nacht und unter der Erde schon im Einstieg
var _brightness: float = 1.0  ## Regler „Helligkeit“: So viel heller ist das Bild, wo es dunkel ist
var _night_light: float  ## ground_light in tiefer Nacht
var _smoke: StandardMaterial3D  ## Rauch aller Häuser. Er leuchtet von selbst, nachts wäre er grellweiß


func setup(data: Dictionary, sun: DirectionalLight3D, environment: Environment, from: float) -> void:
	_data = data
	_sun = sun
	_environment = environment
	time = from
	var deep: Dictionary = (data["times"] as Array).filter(func(row: Dictionary) -> bool: return row["night"] == 1.0)[0]
	_night_light = ground_light(at(data["times"], deep["at"]), angles(data["moon"]), data["moon_shade"])
	var puff: GPUParticles3D = Building.SMOKE.instantiate()
	_smoke = (puff.draw_pass_1 as QuadMesh).material
	puff.free()
	(_environment.sky.sky_material as ShaderMaterial).set_shader_parameter("moon", direction(angles(_data["moon"])))
	_apply()


## Die Figur trägt eine Lampe, die mit der Dunkelheit angeht.
func follow(player: Player, sky_map: SkyMap) -> void:
	_sky_map = sky_map
	_eyes = player.get_node("Head/ShoulderArm/SpringArm3D/Camera3D")
	_lamp = OmniLight3D.new()
	_lamp.omni_attenuation = 0.7
	_hand_lamp = _lamp.duplicate()
	_hand_lamp.light_cull_mask = HAND_LAYER
	_lamp.light_cull_mask &= ~HAND_LAYER
	_lamp.add_child(_hand_lamp)
	_lamp.visible = false
	player.get_node("Head").add_child(_lamp)


## Stellt die Uhr und hält sie an (Bilder, Messungen, Tests).
func hold(at_time: float) -> void:
	time = at_time
	_held = true
	_apply()


## Rechnet gleich nach: Im Esc-Menü steht _process still.
func set_brightness(value: float) -> void:
	_brightness = value
	_apply()


func _process(delta: float) -> void:
	if not _held:
		time = fposmod(time + delta / float(_data["day_seconds"]), 1.0)
	if _lamp != null:
		var head: Vector3 = (_lamp.get_parent() as Node3D).global_position
		var open: float = _sky_map.openness(head)
		_dark = move_toward(_dark, maxf(night, 1.0 - open), delta / FADE)
		_glow = move_toward(_glow, maxf(night, _sky_map.gloom(head)), delta / FADE)
		var light: Dictionary = _data["figure_light"]
		var own_eyes: bool = get_viewport().get_camera_3d() == _eyes
		_lamp.light_energy = _glow * light["energy" if own_eyes else "map_energy"] * lerpf(light["deep"], 1.0, pow(open, 4.0))  # sonst wäre es unten heller als am Eingang
		_lamp.light_color = Color.html(light["color"]).lerp(Color.html(light["outside"]), open)  # draußen kühl: Warm wird nachts das Gras schlammig oliv
		_hand_lamp.light_color = _lamp.light_color
		_lamp.omni_range = light["range" if own_eyes else "map_range"]
		_hand_lamp.light_energy = _lamp.light_energy * HAND_LIGHT
		_hand_lamp.omni_range = _lamp.omni_range
		_lamp.visible = _glow > 0.0
		_lamp.position = LAMP + Vector3.BACK * 0.4 * head.distance_to(_eyes.global_position) if own_eyes else MAP_LAMP
	_apply()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("cave_light", 1.0)  # im Startbildschirm ist Tag, und er liegt nicht unter der Erde
	RenderingServer.global_shader_parameter_set("night_grey", 0.0)
	RenderingServer.global_shader_parameter_set("exposure", 1.0)
	_smoke.albedo_color = Color.WHITE


## Die Werte zu dieser Tageszeit: zwischen zwei Zeilen der Tabelle gleichmäßig überblendet, nach der letzten folgt wieder die erste.
static func at(times: Array, now: float) -> Dictionary:
	var next: int = 1
	while next < times.size() and float(times[next]["at"]) <= now:
		next += 1
	var from: Dictionary = times[next - 1]
	var to: Dictionary = times[next % times.size()]
	var part: float = inverse_lerp(from["at"], 1.0 if next == times.size() else float(to["at"]), now)
	var result: Dictionary = {}
	for key: String in from:
		if from[key] is float:
			result[key] = lerpf(from[key], to[key], part)
		elif from[key] is Array:
			result[key] = angles(from[key]).lerp(angles(to[key]), part)
		elif key != "name":
			result[key] = Color.html(from[key]).lerp(Color.html(to[key]), part)
	return result


static func angles(entry: Array) -> Vector2:
	return Vector2(entry[0], entry[1])


## Von hier zum Himmel: x = Grad von Norden (-z) über Osten (+x), y = Grad über dem Horizont.
static func direction(degrees: Vector2) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(degrees.y)).rotated(Vector3.DOWN, deg_to_rad(degrees.x))


## So viel ihres Lichts kommt beim Land an, wenn Sonne oder Mond so viele Grad hoch stehen und ihre Schatten so dunkel sind (1 = ganz).
static func lit(height: float, shade: float) -> float:
	return lerpf(1.0, LIT * clampf(height / LOW, 0.0, 1.0), shade)


## So hell ist das Land in der Karte im Mittel: überall das Licht des Himmels, auf einem Teil dazu Sonne oder Mond, je nachdem, wie hoch sie
## stehen (place). Das Blau, in dem der Boden nachts liegt, schluckt davon so viel wie in blocks.gdshader: im Mondlicht nur die Wurzel.
static func ground_light(now: Dictionary, place: Vector2, shade: float) -> float:
	var ground: Color = (now["map_ground"] as Color).srgb_to_linear()
	return ((now["ambient"] as Color).srgb_to_linear() * ground).get_luminance() * now["ambient_energy"] \
		+ ((now["light"] as Color).srgb_to_linear() * Color(sqrt(ground.r), sqrt(ground.g), sqrt(ground.b))).get_luminance() \
		* now["energy"] * smoothstep(0.0, 4.0, place.y) * maxf(0.0, sin(deg_to_rad(place.y))) * lit(place.y, shade)


## Farbe für alle Shader. In project.godot steht sie als „vec3“: „color“ hieße dort vec4, und der Editor lehnt den Shader ab
func _share(key: String, color: Color) -> void:
	RenderingServer.global_shader_parameter_set(key, Vector3(color.r, color.g, color.b))


func _apply() -> void:
	var now: Dictionary = at(_data["times"], time)
	night = now["night"]
	lamps = now["lamps"]
	# Ein Licht für beide: An den zwei Wechseln leuchtet es nicht, man sieht keinen Sprung
	var place: Vector2 = now["sun"] if night < 0.5 else angles(_data["moon"])
	_sun.basis = Basis.looking_at(-direction(place.snappedf(STEP)))
	_sun.light_color = now["light"]
	_sun.shadow_opacity = 1.0 if night < 0.5 else float(_data["moon_shade"])  # das eigene Licht der Figur ist warm: In einem tiefen Mondschatten sähe der Boden schmutzig aus
	var camera: Camera3D = get_viewport().get_camera_3d()
	var open: float = 1.0 if _sky_map == null or camera == null else _sky_map.openness(camera.global_position)
	# Ohne Schatten schiene sie durch den Fels. Mit Schatten blieben noch helle Striche in den Ecken, wenn sie so tief steht, dass ihr Strahl
	# den Rand der gezeichneten Welt im Fels erreicht: Dann verdeckt sie kein Land mehr.
	var in_rock: float = 1.0
	if _sun.shadow_enabled:
		in_rock = 0.0 if open == 1.0 else smoothstep(0.5, 0.8, _sky_map.depth(camera.global_position) / maxf(0.01, tan(deg_to_rad(place.y))) / _environment.fog_depth_end)
	_sun.light_energy = now["energy"] * smoothstep(0.0, 4.0, place.y) * lerpf(1.0, open, in_rock)
	_sun.visible = _sun.light_energy > 0.0  # spart die Schatten
	# Tief unter der Erde ist es zu jeder Tageszeit gleich dunkel
	var cave_light: float = minf(1.0, _data["cave_light"] / ((now["ambient"] as Color).srgb_to_linear().get_luminance() * now["ambient_energy"]))
	RenderingServer.global_shader_parameter_set("cave_light", cave_light)
	var seen: Environment = _environment if camera == null or camera.environment == null else camera.environment
	var ground: Color = Color.WHITE if seen == _environment else now["map_ground"]  # nur die Karte hat eine eigene Umgebung
	# In der Karte graut das Gras schon in der Dämmerung: Auf sattem Grün wird Fackelschein giftig gelbgrün
	RenderingServer.global_shader_parameter_set("night_grey", _data["night_grey"] * (night if seen == _environment else minf(1.0, 1.6 * night)))
	var colors: Dictionary[String, Color] = {"map_ground": ground, "sky_high": now["sky"] * ground, "sky_low": now["horizon"] * ground,
		"sun_core": now["sun_core"]}
	for key: String in colors:
		_share(key, colors[key].srgb_to_linear())  # bei globalen Werten rechnet Godot nicht selbst um
	RenderingServer.global_shader_parameter_set("sun_glow", Color(now["glow"], now["glow_strength"]).srgb_to_linear())
	RenderingServer.global_shader_parameter_set("sun_place", direction(now["sun"]))
	RenderingServer.global_shader_parameter_set("sun_glow_size", now["glow_size"])
	RenderingServer.global_shader_parameter_set("haze_range", Vector2(seen.fog_depth_begin, seen.fog_depth_end) if seen.fog_enabled else Vector2(1e6, 2e6))
	_share("sky_top", now["sky"])  # der Himmel, den man im Wasser sieht
	_share("sky_horizon", now["horizon"])
	_smoke.albedo_color = (now["cloud"] as Color).lerp(Color.html(_data["night_smoke"]), night)  # im Abendrot so warm wie die Wolken
	# In der Karte muss man nachts führen können. In der Dämmerung sind Sonne und Mond aus, trotzdem wird sie nie dunkler als in der Nacht
	var map_night: float = _brightness * float(_data["map_night"])
	var lack: float = _night_light / ground_light(now, place, _sun.shadow_opacity)
	var map_exposure: float = maxf(lerpf(1.0, map_night, night), map_night * lack)
	RenderingServer.global_shader_parameter_set("map_lamp", maxf(1.0, lack))  # die Lampen sollen dabei nicht greller werden als in der Nacht
	for environment: Environment in [_environment, null if camera == null else camera.environment]:  # die Karte hat eine eigene
		if environment != null:
			environment.ambient_light_color = now["ambient"]
			environment.ambient_light_energy = now["ambient_energy"]
			environment.fog_light_color = now["horizon"] if environment == _environment else now["horizon"] * ground
			environment.tonemap_exposure = lerpf(1.0, _brightness, _dark) if environment == _environment else map_exposure
	RenderingServer.global_shader_parameter_set("exposure", seen.tonemap_exposure)
	if floori(time * SKY_STEPS) == _sky_step:
		return
	_sky_step = floori(time * SKY_STEPS)
	var sky: ShaderMaterial = _environment.sky.sky_material
	for key: String in ["light", "night"]:
		sky.set_shader_parameter(key, now[key])
	_share("cloud_light", (now["cloud"] as Color).srgb_to_linear())
	_share("cloud_shade", (now["cloud_shade"] as Color).srgb_to_linear())
	RenderingServer.global_shader_parameter_set("cloud_lamp", direction(now["sun"]).lerp(direction(angles(_data["moon"])), smoothstep(0.3, 0.7, night)))
	# Am Ende des Tages ist das Wolkenbild eine ganze Zahl von Malen durchgezogen, sonst spränge es
	_drift = Vector2(ceilf(float(_data["day_seconds"]) * float(_data["cloud_speed"])) * time, 0.0)
	RenderingServer.global_shader_parameter_set("cloud_drift", _drift)
