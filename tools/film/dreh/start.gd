class Driver extends "res://_schau/film.gd":
	## Szene: Startbildschirm mit lebendem Dorf
	func _init() -> void: MenuStage.on = true
	func run() -> void:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		RenderingServer.render_loop_enabled = false
		var b: MenuStage = null
		for i: int in 900:
			await _f(1); var a: Array = get_tree().root.find_children("*", "MenuStage", true, false)
			if not a.is_empty(): b = a[0]
			if b != null and b._steps.is_empty(): break
		await _f(40); print("* Bühne steht, Bild ", Engine.get_process_frames())
		RenderingServer.render_loop_enabled = true; await _f(6); print("* ANFANG start ", Engine.get_process_frames(), " um ", Time.get_ticks_msec())
		await warte(4.0)
		print("* SCHNITT start ", Engine.get_process_frames(), " um ", Time.get_ticks_msec()); await ende()
