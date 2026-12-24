class_name Buffs
extends RefCounted
## Wirkungen auf Zeit für eine Einheit oder die Figur, z. B. ein Segen oder Frost: dieselben Werte-Änderungen wie bei
## Forschung und Verzauberung ({"stat", "op", "value"}), nur mit Ablaufzeit.

var _running: Dictionary = {}  ## Name der Wirkung -> {"effects", "left"}


## Dieselbe Wirkung noch einmal beginnt neu, statt sich zu verdoppeln.
func add(id: String, effects: Array, seconds: float) -> void:
	if not effects.is_empty() and seconds > 0.0:
		_running[id] = {"effects": effects, "left": seconds}


func tick(delta: float) -> void:
	if _running.is_empty():
		return  # fast immer; so entsteht nicht für jeden Menschen in jedem Schritt eine Liste
	for id: String in _running.keys():
		_running[id]["left"] -= delta
		if _running[id]["left"] <= 0.0:
			_running.erase(id)


## Läuft diese Wirkung gerade?
func has(id: String) -> bool:
	return _running.has(id)


func apply(stat_name: String, value: float) -> float:
	for entry: Dictionary in _running.values():
		value = Research.apply_effects(entry["effects"], stat_name, value)
	return value
