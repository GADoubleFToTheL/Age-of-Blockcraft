extends GdUnitTestSuite
## Startbildschirm: Wege zwischen den Seiten, „Weiterspielen“, „Neues Spiel“, „Noch eine Partie“, die Tafel der Siege und Löschen. Was die
## Liste der Spielstände sagt, prüft test_save, ob alles ins Bild passt, test_screen.

const HEADER: Dictionary = {"mode": "normal", "block_names": [], "class": "mage", "level": 3, "play_time": 60.0, "saved_at": "24.12.2026 14:03"}

var _menu: MainMenu


func before_test() -> void:
	SaveGame.dir = "user://test_saves_menu"
	SaveGame.settle_seconds = 0.0
	Wins.path = "user://test_siege.cfg"
	_empty_folder()


func after_test() -> void:
	_menu.free()  # sonst startet gleich die Welt
	GameSession.slot = 0
	GameSession.mode_id = "normal"
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	GameSession.load_save = false
	GameSession.class_id = ""
	GameSession.world_seed = 0
	_empty_folder()
	SaveGame.dir = "user://saves"
	SaveGame.settle_seconds = 60.0
	Wins.path = "user://siege.cfg"


func _empty_folder() -> void:
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))
	DirAccess.remove_absolute(Wins.path)
	for memory: Dictionary in [SaveGame._known, SaveGame._own, SaveGame._sound]:
		memory.clear()


func _open() -> void:
	_menu = load("res://scenes/menu.tscn").instantiate()
	add_child(_menu)


## Datei -> Prüfzahl ihres Inhalts.
func _files() -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		result[file] = FileAccess.get_md5(SaveGame.dir.path_join(file))
	return result


func _buttons() -> Array:
	return _menu.find_children("*", "Button", true, false)


func _click(text: String) -> void:
	for button: Button in _buttons():
		if button.text == text:
			button.pressed.emit()
			return
	fail("Diesen Knopf gibt es nicht: " + text)


func _press_esc() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


## Alles, was gerade zu lesen ist.
func _texts() -> Array:
	return (_menu.find_children("*", "Label", true, false) + _buttons()).filter(func(node: Control) -> bool: return node.is_visible_in_tree()) \
		.map(func(node: Control) -> String: return node.text)


## Esc führt von jeder Seite dorthin, wohin auch „Zurück“ führt: auf die Seite davor. Auf der ersten tut es nichts.
func test_esc_and_back_lead_to_the_page_before() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	_open()
	await get_tree().process_frame
	for way: Array in [["Spielstände", "Löschen"], ["Spielstände", "Neues Spiel", "Normal", "Mittel"], ["Mitwirkende und Lizenzen"],
			["Neues Spiel", "Normal", "Mittel"], ["Neues Spiel", "Endlose Welt, friedlich"]]:
		for by_key: bool in [false, true]:
			var pages: Array = [_texts()]
			for text: String in way:
				_click(text)
				pages.append(_texts())
				assert_array(pages[-1]).is_not_equal(pages[-2])
			while pages.size() > 1:
				pages.pop_back()
				if by_key:
					await _press_esc()
				else:
					_click("Nein, behalten" if _texts().has("Nein, behalten") else "Zurück")
				assert_array(_texts()).override_failure_message("%s, mit Esc: %s" % [way.slice(0, pages.size()), by_key]).is_equal(pages[-1])
	await _press_esc()
	assert_bool(_menu._home.visible and _texts().has("Beenden")).is_true()


## „Weiterspielen“ nimmt den jüngsten Stand, der lädt, nach Datum und nicht nach Alphabet. Lädt keiner, führt „Neues Spiel“ an.
func test_continue_takes_the_newest_save_that_loads() -> void:
	SaveGame.write(1, HEADER.merged({"saved_at": "02.01.2027 08:00"}, true), {"wood": 1})
	SaveGame.write(2, HEADER.merged({"saved_at": "31.12.2026 23:59"}, true), {"wood": 2})
	SaveGame.write(3, HEADER.merged({"saved_at": "03.01.2027 08:00", "mode": "gone"}, true), {"wood": 3})
	_open()
	assert_array(_texts().map(func(text: String) -> String: return text.replace("\u00a0", " "))).contains([
		"Normal · Gegner: Mittel · Magier, Stufe 3 · 1 min · 02.01.2027 08:00", "Platz 3: Der letzte Spielstand lädt nicht. Mehr unter „Spielstände“."])
	var first: Button = _buttons()[0]
	assert_array([first.text, first.theme_type_variation, _buttons()[1].theme_type_variation]).is_equal(["Weiterspielen", &"MainButton", &"BigButton"])
	first.pressed.emit()
	assert_array([GameSession.slot, GameSession.load_save, GameSession.class_id]).is_equal([1, true, "mage"])
	_menu.free()
	for slot: int in [1, 2]:
		DirAccess.remove_absolute(SaveGame.path(slot))
	_open()
	assert_array([_buttons()[0].text, _buttons()[0].theme_type_variation]).is_equal(["Neues Spiel", &"MainButton"])


func test_new_game_takes_the_first_empty_slot() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	SaveGame.write(3, HEADER.duplicate(), {"wood": 3})
	_open()
	_click("Neues Spiel")
	assert_array(_texts()).contains(["Neues Spiel auf Platz 2 – wähle einen Spielmodus"])
	SaveGame.write(2, HEADER.duplicate(), {"wood": 2})
	_menu._show_home()
	_click("Neues Spiel")
	assert_array(_texts()).contains(["Alle drei Plätze sind belegt. Wähle, wo das neue Spiel hin soll.", "Weiterspielen", "Zurück"])


## „Noch eine Partie“ im Siegfenster führt gleich zur Klasse, mit Modus und Grad von dort: auf dem ersten leeren Platz, sonst auf dem der letzten
## Partie. Dann steht da, was aus der Liste fällt. „Zurück“ geht zum Grad, und beim nächsten Mal kommt wieder die erste Seite.
func test_another_game_starts_with_the_class() -> void:
	for slot: int in [1, 3]:
		for game: int in [1, 2]:
			SaveGame.write(slot, HEADER.merged({"game": game}), {"wood": game})
	for full: bool in [false, true]:
		var slot: int = 3 if full else 2
		GameSession.slot = 3
		GameSession.next = {"mode": "long", "difficulty": "hard"}
		_open()
		assert_array(_texts()).contains(["Neues Spiel auf Platz %d, Modus „Lang“, Gegner: Schwer. Wähle deine Klasse – sie bleibt für die ganze Partie." % slot])
		assert_bool(_texts().any(func(text: String) -> bool: return text.begins_with("Achtung: "))).is_equal(full)
		_click("Magier")
		assert_array([GameSession.slot, GameSession.mode_id, GameSession.difficulty_id, GameSession.class_id, GameSession.load_save]) 			.is_equal([slot, "long", "hard", "mage", false])
		_menu.free()
		SaveGame.write(2, HEADER.duplicate(), {"wood": 1})
	GameSession.next = {"mode": "long", "difficulty": "hard"}
	_open()
	_click("Zurück")
	assert_array(_texts()).contains(["Neues Spiel auf Platz 3, Modus „Lang“ – wähle den Schwierigkeitsgrad"])
	_menu.free()
	_open()
	assert_bool(_menu._home.visible).is_true()
	_menu.free()
	GameSession.slot = 0  # die Partie davor hatte keinen Platz und alle sind voll: Ein Spiel ohne Platz ließe sich nie speichern
	GameSession.next = {"mode": "long", "difficulty": "hard"}
	_open()
	assert_bool(_menu._home.visible).is_true()


## Die Zahl aus dem Feld gilt, gezählt werden nur Ziffern, und beim Blättern bleibt sie stehen. Leer oder 0: irgendeine Welt.
func test_the_number_decides_which_world() -> void:
	var worlds: Array[int] = []
	for typed: String in ["48x39 21", "0", "", ""]:
		_open()
		_click("Neues Spiel")
		var field := _menu.find_child("WorldNumber", true, false) as LineEdit
		field.text = typed
		field.text_changed.emit(typed)
		_click("Normal")
		_click("Zurück")
		assert_str((_menu.find_child("WorldNumber", true, false) as LineEdit).text).is_equal("483921" if typed.length() > 1 else typed)
		_click("Endlose Welt, friedlich")
		_click("Magier")
		worlds.append(GameSession.world_seed)
		_menu.free()
	GameSession.next = {"mode": "long", "difficulty": "hard"}  # „Noch eine Partie“ kommt an dem Feld nicht vorbei
	_open()
	_click("Magier")
	worlds.append(GameSession.world_seed)
	assert_int(worlds.pop_front()).is_equal(483921)
	for world: int in worlds:
		assert_int(world).is_between(1, 999999)
	assert_bool(worlds.all(func(world: int) -> bool: return world == worlds[0])).is_false()


## Die Tafel der Siege kommt mit dem ersten Sieg und hat jeden Haken an der richtigen Stelle.
func test_the_board_shows_every_win() -> void:
	Wins.add("gone", "easy")  # eine Klasse, die es hier nicht gibt
	_open()
	assert_array(_menu._home.find_children("*", "GridContainer", true, false)).is_empty()
	Wins.add("mage", "easy")
	Wins.add("warrior", "hard")
	_menu._show_home()
	assert_array(_texts()).contains(["Deine Siege: 2 von 15"])
	var table: GridContainer = _menu._home.find_children("*", "GridContainer", true, false)[0]
	var checks: Array = []
	for i: int in table.get_child_count():
		if table.get_child(i) is Panel and table.get_child(i).get_child_count() > 0:
			checks.append(Vector2i(i % table.columns, i / table.columns))
	assert_array(checks).is_equal([Vector2i(1, 1), Vector2i(3, 3)])  # Magier auf „Leicht“, Krieger auf „Schwer“


## Löschen räumt den ganzen Platz und nur ihn. Nach „Nein“ und Esc ist jede Datei wie vorher, nach „Ja“ liegt jede Byte für Byte beiseite,
## auch die Zwischendateien: Sonst käme eine davon beim nächsten Nachsehen zurück.
func test_deleting_empties_the_slot_and_keeps_every_file() -> void:
	for slot: int in [1, 2]:
		for game: int in [1, 2, 2]:
			SaveGame.write(slot, HEADER.merged({"game": game, "play_time": Time.get_ticks_usec() * 1.0}, true), {"wood": game})
	_open()
	var before: Dictionary = {}
	for answer: String in ["Nein, behalten", "", "Ja, löschen"]:
		_menu._show_delete(2)
		DirAccess.copy_absolute(SaveGame.path(1), SaveGame.path(2) + ".tmp")
		before = _files()
		if answer.is_empty():
			await _press_esc()
		else:
			_click(answer)
		assert_bool(_files() == before).is_equal(answer != "Ja, löschen")
	assert_array(before.keys()).contains(["slot_2.sav", "slot_2.sav.tmp", "slot_2_previous.sav", "slot_2_other_game.sav"])
	assert_str(_menu._status.text).is_equal("Platz 2 ist jetzt leer.")
	for i: int in 2:
		assert_bool(SaveGame.exists(2)).is_false()
	var after: Dictionary = _files()
	var contents: Array = [before.values(), after.values()]
	for list: Array in contents:
		list.sort()
	assert_array(contents[1]).is_equal(contents[0])
	for file: String in after:
		assert_bool(file.begins_with("slot_1") and after[file] == before[file] or file.begins_with("slot_2_replaced_")).override_failure_message(file).is_true()


## Ein zweites Fenster hat inzwischen gespeichert, oder eine Datei lässt sich nicht umbenennen: Dann bleibt der Platz, und unten steht, warum.
func test_deleting_only_takes_what_was_shown() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	_open()
	_menu._show_delete(1)
	SaveGame.write(1, HEADER.merged({"play_time": 120.0}, true), {"wood": 2})
	_click("Ja, löschen")
	assert_array([_menu._status.text, SaveGame.read(1).get("wood")]).is_equal([MainMenu.CHANGED, 2])
	_menu._show_delete(1)
	var number: int = 1
	while FileAccess.file_exists(SaveGame.kept_path(1, number)):
		number += 1
	DirAccess.make_dir_absolute(SaveGame.kept_path(1, number))  # so scheitert das Umbenennen
	_click("Ja, löschen")
	DirAccess.remove_absolute(SaveGame.kept_path(1, number))
	assert_array([_menu._status.text, SaveGame.read(1).get("wood")]).is_equal([MainMenu.FAILED, 2])
