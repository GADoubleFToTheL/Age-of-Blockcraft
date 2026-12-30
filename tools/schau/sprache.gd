class Driver extends "res://tools/schau/fenster.gd".Driver:
	## Dieselben Seiten und Fenster wie fenster.gd, jedes einmal, in einer anderen Sprache:
	## EXTRA="--language en" tools/schauen.sh englisch tools/schau/sprache.gd 900
	## PROBE=1 tools/schauen.sh probe tools/schau/sprache.gd 900 nimmt die Probe-Übersetzung (tests/pseudo_translation.gd). „OHNE KLAMMERN“ nennt dann,
	## was am Übersetzen vorbeigeht, „ZU LANG“, wo ein Text von 40 % mehr Länge aus seinem Knopf oder Fenster ragt: Dort ist es eng.
	## BLICKE="13 18" macht nur Bilder, deren Name so anfängt, geprüft wird trotzdem alles.
	const Pseudo := preload("res://tests/pseudo_translation.gd")

	func _init() -> void:
		super()
		if OS.get_environment("PROBE") == "1":
			Options._system = "en"
			Pseudo.start()

	func _page(name: String) -> void:
		await _f(4)
		var root: Window = get_tree().root
		if OS.get_environment("PROBE") == "1" and not Pseudo.leaks(root).is_empty():
			print("* OHNE KLAMMERN: %s: %s" % [name, Pseudo.leaks(root)])
		for frame: Control in root.find_children("*", "PanelContainer", true, false) + root.find_children("*", "Button", true, false):
			var inside: Rect2 = frame.get_global_rect().grow(0.5).intersection(get_viewport().get_visible_rect())
			for part: Control in [frame] + frame.find_children("*", "Label", true, false):
				if part.theme_type_variation in [&"PointSign", &"KeyCap", &"Ribbon"]:
					continue  # Fähnchen und Taste hängen mit Absicht über die Ecke
				if part.is_visible_in_tree() and not inside.encloses(part.get_global_rect()):
					print("* ZU LANG: %s: %s ragt %s hinaus" % [name, part.get_class() if part == frame and not part is Button else "„%s“" % part.atr(part.text), 
						(part.get_global_rect().merge(inside).size - inside.size).ceil()])
		var wanted: Array = Array(OS.get_environment("BLICKE").split(" ", false))
		if wanted.is_empty() or wanted.any(func(start: String) -> bool: return name.begins_with(start)):
			await _shot(name)
