extends GdUnitTestSuite
## Seite „Steuerung“: Jede Eingabe steht darauf, mit der Taste, auf der sie wirklich liegt.

const SCOPES: Array = ["everywhere", "figure", "map", "inventory"]

var _window: SettingsWindow


func before_test() -> void:
	_window = auto_free(SettingsWindow.new())
	add_child(_window)
	_window._show_page("controls")


func after_test() -> void:
	InputMap.load_from_project_settings()


## Die Eingaben des Spiels, ohne die von Godot mitgebrachten.
func _inputs() -> PackedStringArray:
	var project := ConfigFile.new()
	project.load("res://project.godot")
	return project.get_section_keys("input")


## Was auf der Seite bei dieser Eingabe steht.
func _shown(action: String) -> String:
	var keys: Array[Node] = _window._page.find_children(action, "Control", true, false)
	assert_int(keys.size()).override_failure_message("'%s' steht %d-mal auf der Seite „Steuerung“" % [action, keys.size()]).is_equal(1)
	return "" if keys.is_empty() else keys[0].get("text")


func test_every_input_is_on_the_page() -> void:
	assert_int(_inputs().size()).is_greater(40)
	var expected: Dictionary = {"inventory": "I", "jump": "Leertaste", "map_view": "Tab", "mine": "Linke Maustaste", "map_zoom_in": "Mausrad hoch",
		"hotbar_9": "9", "release_mouse": "Esc", "fullscreen": "F11"}
	for action: String in _inputs():
		assert_str(_shown(action)).is_not_empty().is_not_equal("?")
		if expected.has(action):
			assert_str(_shown(action)).is_equal(expected[action])
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	InputMap.action_erase_events("inventory")
	InputMap.action_add_event("inventory", key)
	_window._show_page("controls")
	assert_str(_shown("inventory")).is_equal("J")  # die echte Belegung, nicht die Vorgabe


func test_the_data_fits_the_inputs() -> void:
	var names: Array = []
	for action: String in Controls.actions():
		var entry: Dictionary = Controls.actions()[action]
		assert_bool(entry.has("text") or _inputs().has(action)).override_failure_message("'%s' gibt es in project.godot nicht" % action).is_true()
		assert_bool(entry.has("text") or SCOPES.has(entry.get("scope"))).override_failure_message("'%s' gilt nirgends" % action).is_true()
		assert_array(names).not_contains([entry["name"]])
		names.append(entry["name"])
