func _ready() -> void:
	Program.demo = OS.get_environment("FASSUNG") == "probe"  # FASSUNG=probe: wie in der kostenlosen Probefassung
	MenuStage.on = false  # ohne Grafikkarte kostet sie bis zu einer Minute; wer sie im Bild haben will, schaltet sie in _init seines Driver ein
	var d := Driver.new(); d.name = "Driver"; d.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(d)
	await get_tree().process_frame
	await get_tree().process_frame
	d.run()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
