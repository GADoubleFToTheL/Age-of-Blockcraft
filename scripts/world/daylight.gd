class_name Daylight
extends Node
## Die Uhr der Welt: stellt Sonne, Mond, Umgebungslicht, Dunst und Himmel nach der Tageszeit. Alle Werte stehen in data/daylight.json.
## Wo es dunkel ist, gibt sie der Figur Licht mit.

const STEP: float = 0.1  ## Grad: So weit rückt die Sonne auf einmal, sonst flimmern die Schattenkanten
const SKY_STEPS: float = 10000.0  ## so oft am Tag (elfmal je Sekunde) bekommt der Himmel neue Werte: Nach jedem Mal rechnet Godot auch sein Spiegelbild neu
const FADE: float = 0.6  ## Sekunden, in denen die Lampe der Figur auf- oder abblendet
const LIT: float = 0.75  ## So viel vom Land liegt in Sonne oder Mond, der Rest im Schatten (aus zwei Kartenbildern gemessen: 0,64 und 0,78)
const LAMP := Vector3(0.3, 0.2, 0.3)  ## Platz der Lampe vom Kopf aus: hinter der Schulter steckt sie nie in der Wand
const HAND_LAYER: int = 2  ## Ebene von allem, was man in der Ich-Sicht in der Hand hält
const HAND_LIGHT: float = 0.5  ## So viel vom Licht der Lampe bekommt es, wie der Boden ein paar Blöcke weiter: Ganz nah davor wäre es nachts heller als am Tag

var time: float = 0.0  ## Anteil des Tages, 0 = Morgen
var night: float = 0.0  ## 0 = Tag, 0.5 = Dämmerung, 1 = Nacht

var _data: Dictionary
var _sun: DirectionalLight3D
var _environment: Environment
var _held: bool = false
var _sky_step: int = -1
var _sky_map: SkyMap
var _lamp: OmniLight3D
var _hand_lamp: OmniLight3D  ## dieselbe Lampe nur für die Hand der Ich-Sicht
var _eyes: Camera3D  ## Kamera der Figur: im Kopf oder weiter hinten
var _dark: float = 0.0  ## 0 = freier Himmel bei Tag, 1 = Nacht oder tief unter der Erde
var _brightness: float = 1.0  ## Regler „Helligkeit“: So viel heller ist das Bild, wo es dunkel ist
var _night_light: float  ## ground_light in tiefer Nacht
var _smoke: StandardMaterial3D  ## Rauch aller Häuser. Er leuchtet von selbst, nachts wäre er grellweiß


func setup(data: Dictionary, sun: DirectionalLight3D, environment: Environment, from: float) -> void:
	_data = data
	_sun = sun
	_environment = environment
	time = from
	var deep: Dictionary = (data["times"] as Array).filter(func(row: Dictionary) -> bool: return row["night"] == 1.0)[0]
	_night_light = ground_light(at(data["times"], deep["at"]), angles(data["moon"]))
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
	_lamp.light_color = Color.html(_data["figure_light"]["color"])
	_lamp.omni_range = _data["figure_light"]["range"]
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
		_dark = move_toward(_dark, maxf(night, 1.0 - _sky_map.openness(head)), delta / FADE)
		_lamp.light_energy = _data["figure_light"]["energy"] * _dark
		_hand_lamp.light_energy = _lamp.light_energy * HAND_LIGHT
		_lamp.visible = _dark > 0.0
		_lamp.position = LAMP + Vector3.BACK * 0.4 * head.distance_to(_eyes.global_position)
	_apply()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("cave_light", 1.0)  # im Startbildschirm ist Tag, und er liegt nicht unter der Erde
	RenderingServer.global_shader_parameter_set("night_grey", 0.0)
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


## So hell ist das Land im Mittel: überall das Licht des Himmels, auf dem Teil LIT dazu Sonne oder Mond, je nachdem, wie hoch sie stehen (place).
static func ground_light(now: Dictionary, place: Vector2) -> float:
	return (now["ambient"] as Color).srgb_to_linear().get_luminance() * now["ambient_energy"] \
		+ (now["light"] as Color).srgb_to_linear().get_luminance() * now["energy"] * smoothstep(0.0, 4.0, place.y) * maxf(0.0, sin(deg_to_rad(place.y))) * LIT


func _apply() -> void:
	var now: Dictionary = at(_data["times"], time)
	night = now["night"]
	# Ein Licht für beide: An den zwei Wechseln leuchtet es nicht, man sieht keinen Sprung
	var place: Vector2 = now["sun"] if night < 0.5 else angles(_data["moon"])
	_sun.basis = Basis.looking_at(-direction(place.snappedf(STEP)))
	_sun.light_color = now["light"]
	var camera: Camera3D = get_viewport().get_camera_3d()
	var open: float = 1.0 if _sky_map == null or camera == null else _sky_map.openness(camera.global_position)
	_sun.light_energy = now["energy"] * smoothstep(0.0, 4.0, place.y) * (1.0 if _sun.shadow_enabled else open)  # ohne Schatten schiene sie durch Fels
	_sun.visible = _sun.light_energy > 0.0  # spart die Schatten
	# Tief unter der Erde ist es zu jeder Tageszeit gleich dunkel
	var cave_light: float = minf(1.0, _data["cave_light"] / ((now["ambient"] as Color).srgb_to_linear().get_luminance() * now["ambient_energy"]))
	RenderingServer.global_shader_parameter_set("cave_light", cave_light)
	RenderingServer.global_shader_parameter_set("night_grey", _data["night_grey"] * night)
	RenderingServer.global_shader_parameter_set("sky_top", now["sky"])  # der Himmel, den man im Wasser sieht
	RenderingServer.global_shader_parameter_set("sky_horizon", now["horizon"])
	_smoke.albedo_color = Color.WHITE.lerp(Color.html(_data["night_smoke"]), night)
	# In der Karte muss man nachts führen können. In der Dämmerung sind Sonne und Mond aus, trotzdem wird sie nie dunkler als in der Nacht
	var map_night: float = _brightness * float(_data["map_night"])
	var map_exposure: float = maxf(lerpf(1.0, map_night, night), map_night * _night_light / ground_light(now, place))
	for environment: Environment in [_environment, null if camera == null else camera.environment]:  # die Karte hat eine eigene
		if environment != null:
			environment.ambient_light_color = now["ambient"]
			environment.ambient_light_energy = now["ambient_energy"]
			environment.fog_light_color = now["horizon"]
			environment.tonemap_exposure = lerpf(1.0, _brightness, _dark) if environment == _environment else map_exposure
	if floori(time * SKY_STEPS) == _sky_step:
		return
	_sky_step = floori(time * SKY_STEPS)
	var sky: ShaderMaterial = _environment.sky.sky_material
	for key: String in ["horizon", "light", "cloud", "cloud_shade", "night"]:
		sky.set_shader_parameter(key, now[key])
	sky.set_shader_parameter("top", now["sky"])
	sky.set_shader_parameter("sun", direction(now["sun"]))
	# Am Ende des Tages ist das Wolkenbild eine ganze Zahl von Malen durchgezogen, sonst spränge es
	sky.set_shader_parameter("drift", Vector2(ceilf(float(_data["day_seconds"]) * float(_data["cloud_speed"])) * time, 0.0))
