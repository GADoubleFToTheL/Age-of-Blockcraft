extends GdUnitTestSuite
## Was jedes Fenster vom gemeinsamen Rahmen hat: Kreuz und „Zurück“ schließen wie Esc, auch wenn gerade ein Tipp offen ist, die Pfeiltasten
## wählen aus, ein Mausklick lässt nichts gewählt zurück, und eine lange Hilfe bricht um, statt das Fenster breiter zu machen.

const WORLD: PackedScene = preload("res://scenes/world.tscn")


class Page extends Control:
	var closed: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("release_mouse"):
			closed += 1


var _screen: SubViewport
var _page: Page
var _frame: WindowFrame
var _buttons: Array[Button] = []


func before_test() -> void:
	_screen = auto_free(SubViewport.new())
	_screen.size = Vector2i(1152, 648)
	add_child(_screen)
	_page = Page.new()
	_page.theme = WindowFrame.look()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_page)
	_frame = WindowFrame.open_in(_page, "Probe")
	_buttons.clear()
	for text: String in ["eins", "zwei"]:
		var button := Button.new()
		button.text = text
		button.custom_minimum_size.x = 300.0
		_frame.body.add_child(button)
		_buttons.append(button)
	_frame.show_help("{interact} oder {release_mouse}: schließen, und dazu noch ein Satz, der nie im Leben in eine Zeile passt", "Zurück")
	for i: int in 3:
		await get_tree().process_frame


func _arrow() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_DOWN
	event.pressed = true
	_screen.push_input(event)


func _click(at: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at.get_global_rect().get_center()
		_screen.push_input(event)
	await get_tree().process_frame


## Die Maus ruht auf etwas, bis Godots Tipp aufgeht, und dann kommt Esc, beides wie vom Betriebssystem. Ein InputEventAction geht an dem Tipp vorbei.
func _esc_over(at: Control) -> void:
	for i: int in 3:
		await get_tree().process_frame  # bis jedes Fenster seine Größe hat
	get_viewport().notification(NOTIFICATION_VP_MOUSE_ENTER)  # ohne Bildschirm sagt das sonst niemand
	for spot: Vector2 in [Vector2.ONE, at.get_global_rect().get_center()]:  # erst weg davon: Wo er schon offen war, kommt er nur nach einer Bewegung wieder
		var motion := InputEventMouseMotion.new()
		motion.position = get_viewport().get_final_transform() * spot
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await get_tree().process_frame
	await get_tree().create_timer(0.7).timeout
	assert_array(get_window().get_embedded_subwindows()).override_failure_message("kein Tipp auf %s" % at).has_size(1)
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
	assert_array(get_window().get_embedded_subwindows()).override_failure_message("der Tipp auf %s ist noch da" % at).is_empty()


func test_cross_and_back_close_like_esc() -> void:
	await _click(_frame.cross)
	assert_int(_page.closed).is_equal(1)
	await _click(_frame.back)
	assert_int(_page.closed).is_equal(2)
	_frame.show_help("")
	assert_bool(_frame.back.visible).is_false()


## Ein Esc schließt Tipp und Fenster zusammen. Godot schloss sonst erst nur den Tipp, und im Inventar liegt die Maus fast immer auf einem Feld.
func test_one_esc_closes_hint_and_window() -> void:
	GameSession.load_save = false
	GameSession.class_id = "mage"
	var world: Node = auto_free(WORLD.instantiate())
	add_child(world)
	GameSession.class_id = ""
	world._terrain.set_process(false)  # hier braucht niemand Boden
	var player: Player = world._player
	var hud: Hud = player._hud
	for window: Control in [hud.inventory_window, hud.stock_window, hud.research_tree, hud.magic_tree, hud.class_tree, player._goals, hud.train_window,
			hud.convert_window, hud.enchant_window, hud.pause_menu]:
		player._set_window(window, "release_mouse")
		if window.get("_frame").title.text.is_empty():
			window.get("_frame").show_title("Ein Haus")
		await _esc_over(window.get("_frame").cross)
		assert_bool(window.visible or get_tree().paused or player._window != null).override_failure_message(window.name + " ist noch offen").is_false()
	# Hängt etwas am Mauszeiger, kommt es dabei ins Inventar zurück.
	player.inventory.add("wood", 3)
	player.inventory.add("stone", 5)
	player._set_window(hud.inventory_window, "inventory")
	hud.inventory_window.click_slot(0)
	assert_dict(player.inventory.hand).is_not_empty()
	await _esc_over(hud.inventory_window._slots[1])
	assert_object(player._window).is_null()
	assert_array([player.inventory.hand, player.inventory.count("wood"), player.inventory.count("stone")]).is_equal([{}, 3, 5])
	# Einstellungen über dem Esc-Menü: Wartet eine Taste, bricht Esc nur das ab, danach geht es Seite für Seite zurück.
	player._set_window(hud.pause_menu, "release_mouse")
	(hud.pause_menu.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Einstellungen")[0] as Button).pressed.emit()
	var settings: SettingsWindow = hud.pause_menu.find_children("*", "SettingsWindow", true, false)[0]
	settings._show_page("controls")
	settings._wait_for("jump")
	await _esc_over(settings._frame.cross)
	assert_str(settings._waiting).is_empty()
	assert_bool(settings.is_queued_for_deletion()).is_false()
	await _esc_over(settings._frame.cross)
	assert_bool(is_instance_valid(settings)).is_false()
	assert_bool(get_tree().paused and hud.pause_menu.visible).is_true()
	await _esc_over(hud.pause_menu._difficulty)
	assert_bool(get_tree().paused or hud.pause_menu.visible).is_false()
	# Die Frage vor dem Überschreiben: Esc ist auch hier die vorsichtige Antwort.
	var answers: Array = []
	(func() -> void: answers.append(await OverwriteWindow.ask(self, {"mode": "normal", "block_names": [], "class": "mage"}, false, false))).call()
	await get_tree().create_timer(OverwriteWindow.lock_seconds + 0.1).timeout
	await _esc_over(find_children("*", "OverwriteWindow", false, false)[0]._frame.cross)
	assert_array(answers).is_equal(["back"])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## „Zurück“ steht links, die sichere Antwort auf eine Frage rechts, auch wenn sich danach die Hilfe ändert. Esc steht direkt bei ihr, der rote
## Knopf hält Abstand.
func test_back_is_left_and_the_safe_answer_right() -> void:
	assert_float(_frame.back.global_position.x).is_less(_frame.foot.global_position.x)
	var yes: Button = _frame.ask("Löschen", "Behalten")
	_frame.show_help("Das ging schief.", "Behalten")
	for i: int in 3:
		await get_tree().process_frame
	assert_float(_frame.back.global_position.x).is_greater(yes.global_position.x)
	assert_float(_frame.back.global_position.x - yes.get_global_rect().end.x).is_greater_equal(WindowFrame.APART)
	var key: KeyText = _frame.actions.get_child(-1)
	assert_str(key.text).is_equal("Esc")
	assert_float(_frame.back.global_position.x - key.get_global_rect().end.x).is_between(1.0, 16.0)


## Beim Öffnen ist nichts gewählt: Die Leertaste (Springen) löste es sonst aus.
func test_arrows_choose_and_the_mouse_lets_go() -> void:
	assert_object(_screen.gui_get_focus_owner()).is_null()
	_arrow()
	assert_object(_screen.gui_get_focus_owner()).is_same(_buttons[0])
	_arrow()
	assert_object(_screen.gui_get_focus_owner()).is_same(_buttons[1])
	var clicks: Array[String] = []
	for button: Button in _buttons:
		button.pressed.connect(func() -> void: clicks.append(button.text))
	await _click(_buttons[0])
	assert_array(clicks).is_equal(["eins"])
	assert_object(_screen.gui_get_focus_owner()).is_null()
	_frame.first = _buttons[1]
	_arrow()
	assert_object(_screen.gui_get_focus_owner()).is_same(_buttons[1])
	_frame.keeps_choice = true  # im Startbildschirm
	await _click(_buttons[0])
	assert_object(_screen.gui_get_focus_owner()).is_same(_buttons[0])


func test_a_long_help_wraps() -> void:
	assert_float(_frame.size.x).is_equal(300.0 + 2.0 * 34.0)
	assert_int(_frame.foot._lines.get_line_count()).is_greater(1)
	assert_bool(_frame.get_global_rect().encloses(_frame.foot.get_global_rect())).is_true()


## Der gewählte Reiter bleibt, bis das Fenster wirklich wechselt; ein Klick auf ihn selbst tut nichts.
func test_tabs_only_ask() -> void:
	var asked: Array[String] = []
	_frame.show_tabs({"one": "Eins", "two": "Zwei"}, func(id: String) -> void: asked.append(id))
	_frame.choose_tab("one")
	for id: String in ["one", "two"]:
		_frame.tabs[id].button_pressed = not _frame.tabs[id].button_pressed  # so meldet es ein Klick
		_frame.tabs[id].pressed.emit()
	assert_array(asked).is_equal(["two"])
	assert_array(_frame.tabs.values().map(func(tab: Button) -> bool: return tab.button_pressed)).is_equal([true, false])
