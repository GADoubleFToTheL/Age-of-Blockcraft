class Driver extends "res://_schau/helfer.gd":
	## Wie viel länger rechnet ein Bild bei Nacht, wenn 40 Fackeln im Blick stehen (8 mal 5, je 6 Blöcke auseinander)? Dreißigmal abwechselnd ohne und mit.
	## Gezeichnet wird wirklich, also ohne EXTRA und im kleinen Fenster: RES=960x540 tools/schauen.sh <name> tools/messen/fackeln.gd 1500
	## Ohne Grafikkarte gilt nur der Vergleich. Gezählt wird reine Rechenzeit in ms, fremde Programme stören sie kaum:
	## x = alle Fäden des Programms, y = davon nur die, die das Bild malen (llvmpipe)
	func _cpu() -> Vector2:
		var sum := Vector2.ZERO
		for thread: String in DirAccess.get_directories_at("/proc/self/task"):
			var file: String = "/proc/self/task/%s/" % thread; var ms: float = float(FileAccess.open(file + "schedstat", FileAccess.READ).get_line().get_slice(" ", 0)) / 1000000.0
			sum += Vector2(ms, ms if FileAccess.open(file + "comm", FileAccess.READ).get_line().begins_with("llvmpipe") else 0.0)
		return sum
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
		get_viewport().disable_3d = false
		var times: Dictionary = {false: [], true: []}
		for round: int in 30:
			for lit: bool in ([false, true] if round % 2 == 0 else [true, false]):
				w._lights.visible = lit; await _f(3); var before: Vector2 = _cpu()
				for i: int in 4: await RenderingServer.frame_post_draw
				times[lit].append((_cpu() - before) / 4.0)
				if round == 0: get_viewport().get_texture().get_image().save_png("res://fackeln_%s.png" % ("mit" if lit else "ohne"))
		for part: int in 2:
			var sum: Dictionary = {false: 0.0, true: 0.0}; var more: Array[float] = []
			for round: int in 30:
				for lit: bool in [false, true]: sum[lit] += times[lit][round][part] / 30.0
				more.append(100.0 * times[true][round][part] / times[false][round][part] - 100.0)
			more.sort(); print("* %s, ms je Bild ohne / mit: %.0f / %.0f, %+.1f %%. Je Paar %+.1f %% (die Hälfte liegt zwischen %+.0f und %+.0f)" % [["Programm", "Grafik"][part],
				sum[false], sum[true], 100.0 * sum[true] / sum[false] - 100.0, (more[14] + more[15]) / 2.0, more[7], more[22]])
		get_tree().quit(0)
