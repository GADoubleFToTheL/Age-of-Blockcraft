class Driver extends "res://_schau/helfer.gd":
	## Beispiel-Drehbuch: neue Partie über die Knöpfe des Startbildschirms, Figur, Inventar und Kartenansicht fotografieren.
	## Zeilen mit „* “ am Anfang zeigt schauen.sh an. Weitere Helfer stehen in helfer.gd (_flat ebnet die Umgebung ein, _put setzt eine Einheit).
	func run() -> void:
		await _f(20); await _shot("1_start")
		var welt: Node = await _start("Normal", "Krieger")
		await _settled(20.0); await _shot("2_figur")
		await _act("inventory"); await _f(4); await _shot("3_inventar"); await _act("inventory")
		await _act("map_view"); await _sec(1.5); await _shot("4_karte")
		print("* Zeichenweg ", RenderingServer.get_current_rendering_method(), ", Dorf-Vorrat ", welt._village.stock)
		get_tree().quit(0)
