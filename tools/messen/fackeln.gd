class Driver extends "res://_schau/helfer.gd":
	## Wie viel länger rechnet ein Bild bei Nacht, wenn 40 Fackeln im Blick stehen (8 mal 5, je 6 Blöcke auseinander)? Zehnmal abwechselnd ohne und mit.
	## Gezeichnet wird wirklich, also ohne EXTRA und im kleinen Fenster: RES=960x540 tools/schauen.sh <name> tools/messen/fackeln.gd 1500
	## Ohne Grafikkarte gilt nur der Vergleich. „Programm“ ist die Rechenzeit aller Fäden, fremde Programme stören sie kaum.
	func _cpu() -> float:  # ms
		var parts: PackedStringArray = FileAccess.open("/proc/self/stat", FileAccess.READ).get_line().get_slice(") ", 1).split(" ")
		return (float(parts[11]) + float(parts[12])) * 10.0
	func run() -> void:
		get_viewport().disable_3d = true
		var w: Node = await _start("Endlose Welt, friedlich", "Krieger"); GameSession.slot = 0; w._autosave_seconds = 0.0; w._viewer.view_distance = 96
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): layer.visible = false
		var player: Player = w._player; var world: WorldAccess = w._world_access; var tool: VoxelTool = world._tool
		var at := Vector3i(player.global_position.floor()); at.y = world.generator.get_height(at.x, at.z); await _settled(300.0)
		tool.mode = VoxelTool.MODE_SET
		for layer: Array in [["", 1, 18], ["grass", 0, 0], ["dirt", -3, -1]]:
			tool.value = 0 if layer[0] == "" else world._library.get_model_index_from_resource_name(layer[0]); tool.do_box(at + Vector3i(-26, layer[1], -32), at + Vector3i(26, layer[2], 10))
		for i: int in 40: world.place(at + Vector3i(i % 8 * 6 - 21, 1, -i / 8 * 6), "torch")
		player.set_physics_process(false); player.visible = false; player._interaction.process_mode = Node.PROCESS_MODE_DISABLED; player._interaction._cursor.visible = false
		player._put_at(Vector3(at) + Vector3(0.5, 1.0, 9.0)); w._daylight.hold(0.86)
		var camera := Camera3D.new(); w.add_child(camera); camera.far = 600.0; camera.fov = 75.0
		camera.look_at_from_position(Vector3(at) + Vector3(0.5, 4.5, 9.0), Vector3(at) + Vector3(0.5, 0.0, -10.0)); camera.current = true
		await _sec(2.0); await _settled(300.0)
		var view: RID = get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(view, true); get_viewport().disable_3d = false
		var times: Dictionary = {false: [], true: []}
		for round: int in 10:
			for lit: bool in ([false, true] if round % 2 == 0 else [true, false]):
				w._lights.visible = lit; await _f(5); var cpu: float = _cpu(); var gpu: float = 0.0
				for i: int in 12: await RenderingServer.frame_post_draw; gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
				times[lit].append(Vector2(_cpu() - cpu, gpu) / 12.0)
				if round == 0: get_viewport().get_texture().get_image().save_png("res://fackeln_%s.png" % ("mit" if lit else "ohne"))
		for lit: bool in times: print("* %s Fackeln, ms je Bild (Programm / Grafik): %s" % ["mit" if lit else "ohne", ", ".join(times[lit].map(func(t: Vector2) -> String: return "%.0f / %.0f" % [t.x, t.y]))])
		for part: Array in [["Programm", 0], ["Grafik", 1]]:
			var mean: Dictionary = {}; var middle: Dictionary = {}
			for lit: bool in times:
				var values: Array = times[lit].map(func(t: Vector2) -> float: return t[part[1]]); values.sort()
				mean[lit] = values.reduce(func(sum: float, t: float) -> float: return sum + t) / values.size(); middle[lit] = (values[4] + values[5]) / 2.0
			print("* %s: Mittel %.0f / %.0f ms, %+.1f %%; mittlerer Wert %.0f / %.0f ms, %+.1f %%" % [part[0], mean[false], mean[true], 100.0 * mean[true] / mean[false] - 100.0,
				middle[false], middle[true], 100.0 * middle[true] / middle[false] - 100.0])
		get_tree().quit(0)
