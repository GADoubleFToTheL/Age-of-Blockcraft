class Driver extends "res://_schau/helfer.gd":
	## Jede Seite des Startbildschirms und jedes Fenster im Spiel, voll mit Inhalt, in den fünf üblichen Bildgrößen:
	## RES=3840x2160 tools/schauen.sh fenster tools/schau/fenster.gd 900
	## Umgebung: BLICKE="13 18" nur Bilder, deren Name so anfängt, BREITEN="1920 3440" nur diese Bildgrößen, OBERFLAECHE=1.1 Größe der
	## Oberfläche (0.8 bis 1.1), BUEHNE=1 mit dem Dorf hinter dem Startbildschirm
	## Die Welt dahinter wird nicht gezeichnet (ohne Grafikkarte dauert ein Bild in 4K sonst halbe Minuten).
	const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]

	func _init() -> void:
		MenuStage.on = OS.get_environment("BUEHNE") == "1"

	func _page(name: String) -> void:
		var wanted: Array = Array(OS.get_environment("BLICKE").split(" ", false))
		if not wanted.is_empty() and not wanted.any(func(start: String) -> bool: return name.begins_with(start)):
			return
		var widths: PackedStringArray = OS.get_environment("BREITEN").split(" ", false)
		for extent: Vector2i in SIZES:
			if not widths.is_empty() and str(extent.x) not in widths:
				continue
			get_window().size = extent
			await _shot("%s_%d" % [name, extent.x], 5)
			for panel: PanelContainer in get_tree().root.find_children("*", "PanelContainer", true, false):
				if panel.is_visible_in_tree() and not get_viewport().get_visible_rect().encloses(panel.get_global_rect()):
					print("* RAGT HINAUS: %s in %s: %s" % [name, extent, panel.get_global_rect()])

	func _settings(name: String) -> void:
		_click("Einstellungen")
		for page: String in ["Allgemein", "Grafik", "Steuerung"]:
			_click(page); await _page("%s_%s" % [name, page.to_lower()])
		_click("Zurück"); await _f(2)

	func run() -> void:
		get_viewport().disable_3d = true
		if OS.get_environment("OBERFLAECHE") != "":
			Options.set_value("display", "ui_scale", float(OS.get_environment("OBERFLAECHE")))
		var header: Dictionary = {"mode": "normal", "block_names": [], "class": "builder", "level": 8, "age": 4, "play_time": 36000.0, "saved_at": "24.12.2026 14:03"}
		for game: int in [1, 2]:
			SaveGame.write(1, header.merged({"game": game}), {"wood": 1})
		await _f(20)
		while MenuStage.on and MenuStage.picture() == null: await _f(1)
		if MenuStage.on: await _sec(1.0)
		await _page("01_start")
		await _settings("01")
		_click("Spielstände"); await _page("01_liste")
		_click("Löschen"); await _page("01_loeschen")
		_click("Nein"); _click("Zurück"); _click("Mitwirkende"); await _sec(1.0); await _page("01_mitwirkende")
		_click("Zurück"); _click("Neues Spiel"); await _page("02_modus"); _number()
		await _choose("Normal"); await _page("03_stufe")
		await _choose("Mittel"); await _page("04_klasse")
		await _choose("Magier")
		var world: Node = null
		while world == null or world.name != "World" or world.get("_world_access") == null or not world._player._ground_loaded:
			await _f(2)
			world = get_tree().current_scene
		var player: Player = world._player
		for id: String in player._items:
			world._village.add_stock(id, 1000)
			player.inventory.add(id, 3)
		await _page("05_figur")
		var hud: Hud = player._hud
		var windows: Dictionary = {"06_inventar": hud.inventory_window, "08_forschung": hud.research_tree, "09_magie": hud.magic_tree,
			"10_klasse": hud.class_tree, "10_ziele": player._goals, "11_runentisch": hud.enchant_window, "12_lager": hud.stock_window, "15_menue": hud.pause_menu}
		world._village.counts = {"block": 312, "enemy": 9}  # damit die Balken der Ziele etwas zeigen
		for name: String in windows:
			player._set_window(windows[name]); await _page(name)
			if windows[name] == hud.class_tree:  # die Figur steht auf Stufe 1, da ist fast alles blass: dazu jede Klasse auf der höchsten Stufe
				hud.class_tree.hide()
				var config: Dictionary = GameData.load_json(GameData.CLASSES_PATH)
				for class_id: String in config["classes"]:
					var hero := Hero.new(config, class_id, player._items)
					hero.load_state({"xp": config["levels"].back()})
					var tree := ResearchTree.new()
					tree.set_anchors_preset(Control.PRESET_FULL_RECT)
					hud.add_child(tree)
					tree.setup(world._village, player.inventory, player._items, hero)
					tree.show_tabs(true); tree.open(); await _page("%s_%s" % [name, class_id])
					tree.free()
		await _settings("15")  # das Esc-Menü ist noch offen
		var researched: Dictionary = world._village.research.researched
		world._village.research.researched = researched.merged({"stone_tools": true, "fire": true, "baskets": true})  # jetzt geht „Aufsteigen“
		player._set_window(hud.research_tree); await _page("08_aufsteigen")
		world._village.research.researched = researched
		get_tree().paused = false
		hud.inventory_window.show_station("workbench"); player._set_window(hud.inventory_window); await _page("07_werkbank")
		for id: String in world._buildings_data:
			var data: Dictionary = world._buildings_data[id]
			if not data.has("convert") and data.get("opens", "") != "training":
				continue
			var building: Building = BuildMode.BUILDING_SCENE.instantiate()
			building.setup(id, data, Vector3i(0, 90, 0), false, world._village)
			var window: Control = hud.convert_window if data.has("convert") else hud.train_window
			window.show_building(building); player._set_window(window); await _page("13_" + id)
			player._set_window(null)
			building.free()
		world._play_time = 4980.0; world._village.counts = {"enemy": 54, "lost": 12, "block": 1240}
		player.show_end("won", world._end_text("won"), world._summary(), world._summary_note(), world._again_text("won")); await _page("16_ende")
		if Program.demo:  # FASSUNG=probe
			world._village.research.age = 2; player._show_demo_end(); await _page("16_probefassung")
		player._set_window(null)
		GameSession.slot = 1
		var question := OverwriteWindow.new()
		hud.add_child(question); question._build(header.merged({"game": 3}), true, false); await _page("16_ueberschreiben")
		question.free()
		player._set_map_view(true); await _page("17_karte")
		hud._build_board._tabs[GameData.say("Wehr")].button_pressed = true; hud._build_board._tiles["barracks"].mouse_entered.emit(); await _page("17_kasten")
		hud._build_board._tiles["barracks"].mouse_exited.emit()
		for id: String in world._buildings_data.keys() + ["baustelle"]:  # in der Karte angeklickt
			var site: bool = id == "baustelle"
			var building: Building = BuildMode.BUILDING_SCENE.instantiate()
			building.setup("barracks" if site else id, world._buildings_data["barracks" if site else id], Vector3i(0, 90, 0), site, world._village)
			player._use_building(building); await _page("18_" + id)
			player._set_window(null)
			building.free()
		Program.quit(get_tree())
