class Driver extends "res://_schau/helfer.gd":
	## Welche Funktion kostet in einem gewachsenen Dorf wie viel? Lädt den Spielstand STAND (ganzer Pfad), lässt ihn 10 s laufen und zählt dann SCHRITTE
	## Spielschritte lang (Vorgabe 1200) mit dem Profiler der Engine. Der läuft nur mit -d in EXTRA und kostet selbst ein Fünftel; ohne -d kommt nur die ganze Zeit.
	## Auswerten mit profil.py. Alt und neu nur gleichzeitig vergleichen: Nacheinander täuscht die Last des Rechners.
	var w: Node
	func _cpu() -> float: return float(FileAccess.open("/proc/self/schedstat", FileAccess.READ).get_line().get_slice(" ", 0)) / 1e6
	func run() -> void:
		DirAccess.make_dir_recursive_absolute("user://saves"); DirAccess.copy_absolute(OS.get_environment("STAND"), "user://saves/slot_1.sav")
		await _f(12); print("* Weiterspielen: ", _click("Weiterspielen"))
		for i: int in 3000:
			await _f(2); var s: Node = get_tree().current_scene
			if s != null and s.name == "World" and s.get("_world_access") != null: break
		w = get_tree().current_scene; get_tree().root.disable_3d = true
		while LoadingScreen.is_open(): await _f(1)
		for i: int in 900:
			await _f(1)
			if w._player._ground_loaded and w._player.is_on_floor(): break
		GameSession.slot = 0; w._autosave_seconds = 0.0; w._ai._next_attack = 1e12
		await _f(600)
		var steps: int = maxi(1, int(OS.get_environment("SCHRITTE") if OS.has_environment("SCHRITTE") else "1200")); var c: float = _cpu(); var n: int = Engine.get_physics_frames()
		if EngineDebugger.is_active(): EngineDebugger.profiler_enable("scripts", true)
		while Engine.get_physics_frames() - n < steps: await get_tree().process_frame
		print("* %d Schritte, %.2f ms je Schritt, Leute %d und %d" % [steps, (_cpu() - c) / (Engine.get_physics_frames() - n), w._village.units.size(), w._ai.village.units.size()])
		if EngineDebugger.is_active(): EngineDebugger.profiler_enable("scripts", false)
		await _f(2); get_tree().quit(0)
