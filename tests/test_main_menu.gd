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


## Was auf einem Knopf steht, bei einer Kachel ihr Name.
func _name_on(button: Button) -> String:
	return (button as PictureButton).title.text if button is PictureButton else button.text


func _click(text: String) -> void:
	for button: Button in _buttons():
		if _name_on(button) == text:
			button.pressed.emit()
			return
	fail("Diesen Knopf gibt es nicht: " + text)


func _press(code: Key, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.shift_pressed = shift
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


## Echte Mausklicks auf die Mitte dieses Knopfs, alle in einem Bild.
func _click_really(text: String, times: int = 1) -> void:
	var at: Vector2 = _buttons().filter(func(button: Button) -> bool: return _name_on(button) == text)[0].get_global_rect().get_center()
	for i: int in 2 * times:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = i % 2 == 0
		event.double_click = i == 2  # der zweite Druck
		event.position = at
		_menu.get_viewport().push_input(event, true)
	await get_tree().process_frame


func _press_enter(down: bool, held: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = down
	event.echo = held
	Input.parse_input_event(event)
	await get_tree().process_frame


## Die Seite steht lange genug da, dass ein Klick darauf gewollt ist.
func _look() -> void:
	for i: int in 3:
		await get_tree().process_frame
	OS.delay_msec(MainMenu.FRESH)


## Die Maus ruht darauf, bis Godots Tipp aufgeht.
func _wait_for_tip(at: Control) -> void:
	await _look()
	var motion := InputEventMouseMotion.new()
	motion.position = get_viewport().get_final_transform() * at.get_global_rect().get_center()
	motion.global_position = motion.position
	get_viewport().notification(NOTIFICATION_VP_MOUSE_ENTER)  # ohne Bildschirm sagt das sonst niemand
	Input.parse_input_event(motion)
	await get_tree().create_timer(0.7).timeout
	assert_array(get_window().get_embedded_subwindows()).override_failure_message("kein Tipp auf %s" % at).has_size(1)


## Alles, was gerade zu lesen ist.
func _texts() -> Array:
	return (_menu.find_children("*", "Label", true, false) + _buttons()).filter(func(node: Control) -> bool: return node.is_visible_in_tree()) \
		.map(func(node: Control) -> String: return node.text)


## Esc führt von jeder Seite dorthin, wohin auch „Zurück“ führt: auf die Seite davor. Auf der ersten tut es nichts.
func test_esc_and_back_lead_to_the_page_before() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	_open()
	await get_tree().process_frame
	for way: Array in [["Spielstände", "Löschen"], ["Spielstände", "Neues Spiel", "Weiter mit „Normal“", "Weiter mit „Mittel“"], ["Mitwirkende"],
			["Neues Spiel", "Weiter mit „Normal“", "Weiter mit „Mittel“"], ["Neues Spiel", "Endlose Welt, friedlich", "Weiter mit „Endlose Welt, friedlich“"]]:
		for by_key: bool in [false, true]:
			var pages: Array = [_texts()]
			for text: String in way:
				_click(text)
				if text == "Endlose Welt, friedlich":
					pages.pop_back()  # gewählt ist noch keine neue Seite
				pages.append(_texts())
				assert_array(pages[-1]).is_not_equal(pages[-2])
			while pages.size() > 1:
				pages.pop_back()
				if by_key:
					await _press(KEY_ESCAPE)
				else:
					_click("Nein, behalten" if _texts().has("Nein, behalten") else "Zurück")
				assert_array(_texts()).override_failure_message("%s, mit Esc: %s" % [way.slice(0, pages.size()), by_key]).is_equal(pages[-1])
	await _press(KEY_ESCAPE)
	assert_bool(_menu._home.visible and _texts().has("Beenden")).is_true()


## Ist gerade ein Tipp offen oder steht der Cursor im Zahlenfeld, führt Esc ebenfalls genau eine Seite zurück, und der Tipp geht mit.
func test_one_esc_goes_one_page_back() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	_open()
	await get_tree().process_frame
	_click("Spielstände")
	for step: Array in [[["Löschen"], "Spielstände"], [["Neues Spiel", "Weiter mit „Normal“"], "Spielmodus"], [[], "Spielstände"], [[], ""]]:
		for text: String in step[0]:
			_click(text)
		await get_tree().process_frame  # die Seite davor ist jetzt wirklich weg
		var field := _menu.find_child("WorldNumber", true, false) as LineEdit
		if field != null:
			field.grab_focus()
		await _wait_for_tip(_menu._panel.cross)
		await _press(KEY_ESCAPE)
		assert_array(get_window().get_embedded_subwindows()).is_empty()
		assert_str(_menu._panel.title.text if _menu._panel.visible else "").is_equal(step[1])
	assert_bool(_menu._home.visible and SaveGame.exists(1)).is_true()


## Ein Klick wählt nur: Kachel, Text darunter und blauer Knopf sagen dasselbe, auch wenn die Maus dann auf eine andere zeigt. Wer blättert,
## findet auf jeder Seite seine Wahl wieder, bis er zur ersten zurückgeht.
func test_a_click_chooses_and_the_blue_button_goes_on() -> void:
	var chosen := func() -> Array:
		return [_menu._panel.title.text, _name_on(_buttons().filter(func(button: Button) -> bool: return button.theme_type_variation == &"ChosenTile")[0]),
			(_menu._page.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.theme_type_variation == &"ColumnLabel")[0] as Label).text,
			(_menu._panel.actions.get_child(0) as Button).text]
	_open()
	_menu._show_modes(1)
	assert_array(chosen.call()).is_equal(["Spielmodus", "Normal", "Normal", "Weiter mit „Normal“"])  # die empfohlene
	await _look()
	await _click_really("Lang")
	assert_array(chosen.call()).is_equal(["Spielmodus", "Lang", "Lang", "Weiter mit „Lang“"])
	var other: Button = _buttons().filter(func(button: Button) -> bool: return _name_on(button) == "Schnell")[0]
	other.mouse_entered.emit()
	assert_array(chosen.call()).is_equal(["Spielmodus", "Lang", "Schnell", "Weiter mit „Lang“"])
	other.mouse_exited.emit()
	assert_array(chosen.call()).is_equal(["Spielmodus", "Lang", "Lang", "Weiter mit „Lang“"])
	await _click_really("Weiter mit „Lang“")
	assert_array(chosen.call()).is_equal(["Schwierigkeitsgrad", "Mittel", "Mittel", "Weiter mit „Mittel“"])
	_click("Schwer")
	_click("Weiter mit „Schwer“")
	assert_array(chosen.call()).is_equal(["Klasse", "Magier", "Magier", "Als Magier beginnen"])  # ohne Empfehlung die erste
	_click("Baumeister")
	_click("Zurück")
	assert_array(chosen.call()).is_equal(["Schwierigkeitsgrad", "Schwer", "Schwer", "Weiter mit „Schwer“"])
	_click("Zurück")
	assert_array(chosen.call()).is_equal(["Spielmodus", "Lang", "Lang", "Weiter mit „Lang“"])
	_click("Weiter mit „Lang“")
	assert_array(chosen.call()).is_equal(["Schwierigkeitsgrad", "Schwer", "Schwer", "Weiter mit „Schwer“"])
	_click("Weiter mit „Schwer“")
	assert_array(chosen.call()).is_equal(["Klasse", "Baumeister", "Baumeister", "Als Baumeister beginnen"])
	_menu._show_home()
	_menu._show_modes(1)
	assert_array(chosen.call()).is_equal(["Spielmodus", "Normal", "Normal", "Weiter mit „Normal“"])


## Eine Kachel ist gewählt, sobald eine Taste sie erreicht: Tab hält darum nur an der gewählten und geht dann weiter, einmal rundherum.
func test_tab_does_not_change_the_choice() -> void:
	_open()
	for page: Callable in [_menu._show_modes.bind(1), _menu._show_difficulties.bind(1, "normal"), _menu._show_classes.bind(1, "normal", false)]:
		page.call()
		var tiles: Array = _buttons().filter(func(button: Button) -> bool: return button is PictureButton)
		tiles[-1].pressed.emit()
		tiles[-1].grab_focus()
		var last: String = _menu._chosen
		for back: bool in [false, true]:
			var stops: Array[Control] = []
			while stops.size() < 9 and not tiles[-1] in stops:
				await _press(KEY_TAB, back)
				stops.append(_menu.get_viewport().gui_get_focus_owner())
			assert_str(_menu._chosen).is_equal(last)
			assert_array(stops.filter(func(stop: Control) -> bool: return stop is PictureButton)).is_equal([tiles[-1]])
			assert_array(stops).contains([_menu._panel.back, _menu._panel.actions.get_child(0), _menu._panel.cross])


## Nach einem Doppelklick liegt die Maus schon auf irgendeiner Kachel der nächsten Seite. Unten steht trotzdem die gewählte, bis die Maus sich bewegt.
func test_a_resting_mouse_explains_nothing() -> void:
	_open()
	_menu._show_classes(1, "normal", false)
	var about: Label = _menu._page.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.theme_type_variation == &"ColumnLabel")[0]
	var other: Button = _buttons().filter(func(button: Button) -> bool: return _name_on(button) == "Krieger")[0]
	other.mouse_entered.emit()
	assert_str(about.text).is_equal("Magier")
	await _look()
	var move := InputEventMouseMotion.new()
	move.position = other.get_global_rect().get_center()
	_menu.get_viewport().push_input(move, true)
	assert_str(about.text).is_equal("Krieger")


## Der zweite Klick eines Doppelklicks geht weiter, der danach, ein zweites Enter und eines, das noch gedrückt ist, treffen nicht die Seite, die
## gerade erst aufgegangen ist: Unter „Normal“ liegt „Leicht“, unter „Noch eine Partie“ der „Krieger“. Danach geht beides, und nichts sieht
## zwischendurch gesperrt aus.
func test_a_double_click_stops_at_the_new_page() -> void:
	_open()
	_menu._show_modes(1)
	await _look()
	await _click_really("Normal", 3)
	var grade: Button = _buttons()[0]
	assert_array([_menu._panel.title.text, _name_on(grade), grade.disabled, _menu._chosen]).is_equal(["Schwierigkeitsgrad", "Leicht", false, "medium"])
	for i: int in 3:
		await _click_really("Leicht")  # gezeichnet ist sie jetzt, aber noch keine 0,4 Sekunden lang
	assert_array([_menu._panel.title.text, _menu._chosen]).is_equal(["Schwierigkeitsgrad", "medium"])
	await _look()
	await _click_really("Leicht")
	assert_array([_menu._panel.title.text, _menu._chosen]).is_equal(["Schwierigkeitsgrad", "easy"])
	await _press_enter(true)
	await _press_enter(false)
	assert_str(_menu._panel.title.text).is_equal("Klasse")
	await _press_enter(true)
	for i: int in 3:
		await _press_enter(true, true)  # noch gedrückt
	await _press_enter(false)
	assert_array([_menu._panel.title.text, GameSession.class_id]).is_equal(["Klasse", ""])
	_menu.free()
	GameSession.slot = 1
	GameSession.next = {"mode": "normal", "difficulty": "hard"}  # aus dem Siegfenster
	_open()
	await _click_really("Krieger", 2)
	assert_array([_menu._panel.title.text, _menu._chosen, GameSession.class_id]).is_equal(["Klasse", "mage", ""])
	await _look()
	await _click_really("Zurück")
	assert_str(_menu._panel.title.text).is_equal("Schwierigkeitsgrad")


## Nur die gewählte Figur lebt, dazu die, auf die man zeigt: Fünf Bühnen in jedem Bild neu zu zeichnen kostete zu viel.
func test_only_the_chosen_figure_moves() -> void:
	_open()
	_menu._show_classes(1, "normal", false)
	var stages: Array = _menu._page.find_children("*", "SubViewport", true, false)
	var moving := func() -> Array:
		return stages.map(func(stage: SubViewport) -> bool: return stage.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE and stage.can_process())
	assert_array(moving.call()).is_equal([true, false, false, false, false])
	var tiles: Array = _buttons().filter(func(button: Button) -> bool: return button is PictureButton)
	await _look()
	tiles[2].mouse_entered.emit()
	assert_array(moving.call()).is_equal([true, false, true, false, false])
	tiles[2].mouse_exited.emit()
	tiles[4].pressed.emit()
	assert_array(moving.call()).is_equal([false, false, false, false, true])
	_menu._show_home()
	get_viewport().size_changed.emit()  # Die alte Seite hört das noch, steht aber nirgends mehr: Das darf keinen Skriptfehler geben.


## Unter den Figuren stehen genau die Fähigkeiten der Klasse, auf die man zeigt.
func test_the_class_page_shows_what_the_class_can_do() -> void:
	_open()
	_menu._show_classes(1, "normal", false)
	await _look()
	for tile: Button in _buttons().filter(func(button: Button) -> bool: return button is PictureButton):
		tile.mouse_entered.emit()
		var texts: Array = _texts()
		for class_data: Dictionary in _menu._classes.values():
			for perk: Dictionary in class_data["tree"].values():
				var title: String = perk["name"] if int(perk["level"]) == 1 else "%s (ab Stufe %d)" % [perk["name"], int(perk["level"])]
				assert_bool(texts.has(title)).override_failure_message("%s bei %s" % [perk["name"], _name_on(tile)]) \
					.is_equal(perk.has("ability") and class_data["name"] == _name_on(tile))


## „Weiterspielen“ nimmt den jüngsten Stand, der lädt, nach Datum und nicht nach Alphabet. Lädt keiner, führt „Neues Spiel“ an.
func test_continue_takes_the_newest_save_that_loads() -> void:
	SaveGame.write(1, HEADER.merged({"saved_at": "02.01.2027 08:00"}, true), {"wood": 1})
	SaveGame.write(2, HEADER.merged({"saved_at": "31.12.2026 23:59"}, true), {"wood": 2})
	SaveGame.write(3, HEADER.merged({"saved_at": "03.01.2027 08:00", "mode": "gone"}, true), {"wood": 3})
	_open()
	assert_array(_texts().map(func(text: String) -> String: return text.replace("\u00a0", " "))).contains([
		"Magier, Stufe 3", "Normal · Gegner: Mittel · 1 min · 02.01.2027 08:00", "Platz 3: Der letzte Spielstand lädt nicht. Mehr unter „Spielstände“."])
	var first: Button = _buttons()[0]
	assert_array([first.text, first.theme_type_variation, _buttons()[1].theme_type_variation]).is_equal(["Weiterspielen", &"MainButton", &"BigButton"])
	first.pressed.emit()
	assert_array([GameSession.slot, GameSession.load_save, GameSession.class_id]).is_equal([1, true, "mage"])
	_menu.free()
	for slot: int in [1, 2]:
		DirAccess.remove_absolute(SaveGame.path(slot))
	_open()
	assert_array([_buttons()[0].text, _buttons()[0].theme_type_variation]).is_equal(["Neues Spiel", &"MainButton"])


## Auf dem Ladebild steht das Ziel. Wer schon gewonnen hat, hat keins mehr.
func test_the_loading_screen_names_the_goal() -> void:
	for won: bool in [false, true]:
		if won:
			_menu.free()
		SaveGame.write(1, HEADER.merged({"won": true} if won else {}), {"wood": 1})
		_open()
		_menu._start(1, "normal", true, "mage")
		var goal: String = _texts().filter(func(text: String) -> bool: return text.begins_with("Ziel: ") or text.begins_with("Gewonnen"))[0]
		assert_str(goal.replace("\n", " ")).is_equal("Gewonnen – du spielst weiter." if won else GameData.load_json(GameData.MODES_PATH)["normal"]["goal_text"])


## Unter „Weiterspielen“ steht alles aus dem Stand, umbrochen nur zwischen zwei Angaben und ohne Punkt am Rand einer Zeile.
func test_the_line_under_continue_breaks_between_two_facts() -> void:
	_open()
	for mode_id: String in _menu._modes:
		for class_id: String in _menu._classes:
			for grade: String in _menu._difficulties:
				var text: String = MainMenu.save_text(HEADER.merged({"mode": mode_id, "class": class_id, "difficulty": grade, "level": 8, "play_time": 99999.0}, true),
					_menu._modes, _menu._classes, _menu._difficulties)
				var lines: PackedStringArray = _menu._in_lines(text).split("\n")
				assert_int(lines.size()).override_failure_message(text).is_equal(2)
				assert_str(" · ".join(lines)).is_equal(text)


## Die Mitwirkenden sind lang: Pfeile, Bild auf und ab, Pos1 und Ende rollen. „Zurück“ bleibt dabei gewählt.
func test_keys_roll_a_long_page() -> void:
	_open()
	_click("Mitwirkende")
	var text: RichTextLabel = _menu.find_children("*", "RichTextLabel", true, false)[0]
	while not text.is_finished():
		await get_tree().process_frame
	await get_tree().process_frame
	var bar: VScrollBar = text.get_v_scroll_bar()
	assert_float(bar.max_value).is_greater(bar.page * 10.0)
	for step: Array in [[KEY_DOWN, 0.125], [KEY_PAGEDOWN, 1.125], [KEY_UP, 1.0], [KEY_PAGEUP, 0.0], [KEY_END, bar.max_value / bar.page - 1.0], [KEY_HOME, 0.0]]:
		await _press(step[0])
		assert_float(bar.value / bar.page).override_failure_message("Taste %s: %s" % [OS.get_keycode_string(step[0]), bar.value]).is_equal_approx(step[1], 0.01)
	assert_str((get_viewport().gui_get_focus_owner() as Button).text).is_equal("Zurück")


func test_new_game_takes_the_first_empty_slot() -> void:
	SaveGame.write(1, HEADER.duplicate(), {"wood": 1})
	SaveGame.write(3, HEADER.duplicate(), {"wood": 3})
	_open()
	_click("Neues Spiel")
	assert_array(_texts()).contains(["Neues Spiel auf Platz 2 – wähle einen Spielmodus"])
	SaveGame.write(2, HEADER.duplicate(), {"wood": 2})
	_menu._show_home()
	_click("Neues Spiel")
	var asked: Array = _texts()
	assert_array(asked).contains(["Alle drei Plätze sind belegt. Wähle, wohin das neue Spiel soll.", "Weiterspielen", "Zurück"])
	for text: String in ["Neues Spiel", "Löschen"]:  # wer es sich anders überlegt, findet die Liste, wie sie war
		_click(text)
		await _press(KEY_ESCAPE)
		assert_array(_texts()).is_equal(asked)


## „Noch eine Partie“ im Siegfenster führt gleich zur Klasse, mit Modus und Grad von dort: auf dem ersten leeren Platz, sonst auf dem der letzten
## Partie. Dann steht da, was aus der Liste fällt. Gewählt ist die Klasse von eben, „Zurück“ geht zum Grad von dort, und beim nächsten Mal kommt
## wieder die erste Seite.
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
		_click("Als Magier beginnen")
		assert_array([GameSession.slot, GameSession.mode_id, GameSession.difficulty_id, GameSession.class_id, GameSession.load_save]) \
			.is_equal([slot, "long", "hard", "mage", false])
		_menu.free()
		SaveGame.write(2, HEADER.duplicate(), {"wood": 1})
	GameSession.next = {"mode": "long", "difficulty": "hard"}
	GameSession.class_id = "builder"
	_open()
	assert_array(_texts()).contains(["Als Baumeister beginnen"])
	_click("Zurück")
	assert_array(_texts()).contains(["Neues Spiel auf Platz 3, Modus „Lang“ – wähle den Schwierigkeitsgrad", "Weiter mit „Schwer“"])
	_click("Zurück")
	assert_array(_texts()).contains(["Weiter mit „Lang“"])
	_menu.free()
	_open()
	assert_bool(_menu._home.visible).is_true()
	_menu.free()
	GameSession.slot = 0  # die Partie davor hatte keinen Platz und alle sind voll: Ein Spiel ohne Platz ließe sich nie speichern
	GameSession.next = {"mode": "long", "difficulty": "hard"}
	_open()
	assert_bool(_menu._home.visible).is_true()


## Die Zahl aus dem Feld gilt, gezählt werden nur Ziffern, auch beim Einfügen, und beim Blättern bleibt sie stehen. Leer oder 0: irgendeine Welt.
func test_the_number_decides_which_world() -> void:
	var worlds: Array[int] = []
	for typed: String in ["Welt 48x39 21", "0", "", ""]:
		_open()
		_click("Neues Spiel")
		var field := _menu.find_child("WorldNumber", true, false) as LineEdit
		field.clear()
		field.insert_text_at_caret(typed)
		field.text_changed.emit(field.text)
		_click("Weiter mit „Normal“")
		_click("Zurück")
		assert_str((_menu.find_child("WorldNumber", true, false) as LineEdit).text).is_equal("483921" if typed.length() > 1 else "")
		_click("Endlose Welt, friedlich")
		_click("Weiter mit „Endlose Welt, friedlich“")
		_click("Als Heiler beginnen")
		worlds.append(GameSession.world_seed)
		_menu.free()
	GameSession.next = {"mode": "long", "difficulty": "hard"}  # „Noch eine Partie“ kommt an dem Feld nicht vorbei
	_open()
	_click("Als Heiler beginnen")
	worlds.append(GameSession.world_seed)
	assert_int(worlds.pop_front()).is_equal(483921)
	for world: int in worlds:
		assert_int(world).is_between(1, 999999)
	assert_bool(worlds.all(func(world: int) -> bool: return world == worlds[0])).is_false()


## Wer vorn eine Ziffer zu viel oder einen Buchstaben tippt, tippt danach dort weiter und nicht hinten.
func test_the_caret_stays_where_you_type() -> void:
	_open()
	_click("Neues Spiel")
	var field := _menu.find_child("WorldNumber", true, false) as LineEdit
	field.text = "483921"
	for typed: Array in [["x", "483921", 0], ["5", "548392", 1], ["0", "504839", 2]]:
		field.insert_text_at_caret(typed[0])
		field.text_changed.emit(field.text)
		assert_array([field.text, field.caret_column]).is_equal([typed[1], typed[2]])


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
			await _press(KEY_ESCAPE)
		else:
			_click(answer)
		assert_bool(_files() == before).is_equal(answer != "Ja, löschen")
	assert_array(before.keys()).contains(["slot_2.sav", "slot_2.sav.tmp", "slot_2_previous.sav", "slot_2_other_game.sav"])
	assert_str(_menu._panel.foot.text).is_equal("Platz 2 ist jetzt leer.")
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
	assert_array([_menu._panel.foot.text, SaveGame.read(1).get("wood")]).is_equal([MainMenu.CHANGED, 2])
	_menu._show_delete(1)
	var number: int = 1
	while FileAccess.file_exists(SaveGame.kept_path(1, number)):
		number += 1
	DirAccess.make_dir_absolute(SaveGame.kept_path(1, number))  # so scheitert das Umbenennen
	_click("Ja, löschen")
	DirAccess.remove_absolute(SaveGame.kept_path(1, number))
	assert_array([_menu._panel.foot.text, SaveGame.read(1).get("wood")]).is_equal([MainMenu.FAILED, 2])
