func _ready() -> void:
	MenuStage.on = false  # sie zu zeichnen kostet hier bis zu einer Minute; wer sie im Bild haben will, schaltet sie in _init seines Driver wieder ein
	var d := Driver.new(); d.name = "Driver"; d.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(d)
	await get_tree().process_frame
	await get_tree().process_frame
	d.run()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
