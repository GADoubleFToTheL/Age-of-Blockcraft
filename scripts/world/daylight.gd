class_name Daylight
extends Node
## Die Uhr der Welt: stellt Sonne, Umgebungslicht, Dunst und Himmel nach der Tageszeit. Alle Werte stehen in data/daylight.json.

const STEP: float = 0.1  ## Grad: So weit rückt die Sonne auf einmal, sonst flimmern die Schattenkanten

var time: float = 0.0  ## Anteil des Tages, 0 = Morgen

var _data: Dictionary
var _sun: DirectionalLight3D
var _environment: Environment
var _held: bool = false


func setup(data: Dictionary, sun: DirectionalLight3D, environment: Environment, from: float) -> void:
	_data = data
	_sun = sun
	_environment = environment
	time = from
	_apply()


## Stellt die Uhr und hält sie an (Bilder, Messungen, Tests).
func hold(at_time: float) -> void:
	time = at_time
	_held = true
	_apply()


func _process(delta: float) -> void:
	if not _held:
		time = fposmod(time + delta / float(_data["day_seconds"]), 1.0)
	_apply()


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


func _apply() -> void:
	var now: Dictionary = at(_data["times"], time)
	# Ein Licht für beide: An den zwei Wechseln leuchtet es nicht, man sieht keinen Sprung
	var place: Vector2 = now["sun"] if now["night"] < 0.5 else angles(_data["moon"])
	_sun.basis = Basis.looking_at(-direction(place.snappedf(STEP)))
	_sun.light_color = now["light"]
	_sun.light_energy = now["energy"] * smoothstep(0.0, 4.0, place.y)
	_sun.visible = _sun.light_energy > 0.0  # spart die Schatten
	var camera: Camera3D = get_viewport().get_camera_3d()
	for environment: Environment in [_environment, null if camera == null else camera.environment]:  # die Karte hat eine eigene
		if environment != null:
			environment.ambient_light_color = now["ambient"]
			environment.ambient_light_energy = now["ambient_energy"]
			environment.fog_light_color = now["horizon"]
	var sky: ShaderMaterial = _environment.sky.sky_material
	for key: String in ["horizon", "light", "cloud", "cloud_shade", "night"]:
		sky.set_shader_parameter(key, now[key])
	sky.set_shader_parameter("top", now["sky"])
	sky.set_shader_parameter("sun", direction(now["sun"]))
	# Am Ende des Tages ist das Wolkenbild eine ganze Zahl von Malen durchgezogen, sonst spränge es
	sky.set_shader_parameter("drift", Vector2(ceilf(float(_data["day_seconds"]) * float(_data["cloud_speed"])) * time, 0.0))
