extends GdUnitTestSuite
## Was jedes Fenster vom gemeinsamen Rahmen hat: Kreuz und „Zurück“ schließen wie Esc, die Pfeiltasten wählen aus, ein Mausklick lässt nichts
## gewählt zurück, und eine lange Hilfe bricht um, statt das Fenster breiter zu machen.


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


func test_cross_and_back_close_like_esc() -> void:
	await _click(_frame.cross)
	assert_int(_page.closed).is_equal(1)
	await _click(_frame.back)
	assert_int(_page.closed).is_equal(2)
	_frame.show_help("")
	assert_bool(_frame.back.visible).is_false()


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
