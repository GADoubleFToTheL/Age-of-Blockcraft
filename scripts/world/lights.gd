class_name Lights
extends RefCounted
## Lichter in der Welt: Laternen und Feuer der Häuser. Keines wirft Schatten: Dafür zeichnete jedes seine Umgebung bis zu sechsmal neu.

static var _distance: float = 160.0  ## Blöcke bis zur Kamera: Weiter weg ist jedes Licht aus ("light_distance" in data/settings.json)


## light: "color", "energy" und "range" aus den Daten.
static func create(light: Dictionary) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color.html(light["color"])
	lamp.light_energy = light["energy"]
	lamp.omni_range = light["range"]
	lamp.omni_attenuation = 0.7
	lamp.distance_fade_enabled = true
	_fade(lamp)
	lamp.add_to_group("lights")
	return lamp


static func set_distance(tree: SceneTree, distance: float) -> void:
	_distance = distance
	tree.get_nodes_in_group("lights").map(_fade)


static func _fade(lamp: OmniLight3D) -> void:
	lamp.distance_fade_begin = _distance * 0.75
	lamp.distance_fade_length = _distance * 0.25
