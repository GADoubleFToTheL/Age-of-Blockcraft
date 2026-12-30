extends GdUnitTestSuite
## Gemeinsames Aussehen (assets/ui/theme.tres): Kein Teil fällt auf Godots graues Standard-Aussehen zurück, die Schriften haben alle
## Zeichen, die das Spiel schreibt, und jede Schrift ist auf ihrem Grund gut zu lesen.

const Pseudo := preload("res://tests/pseudo_translation.gd")
const BUTTON: Array[String] = ["normal", "hover", "pressed", "disabled"]
const STYLES: Dictionary = {  ## Typ -> Kästen, die er selbst mitbringt
	"Button": ["normal", "hover", "pressed", "disabled", "focus"], "ChoiceButton": ["pressed", "hover_pressed"],
	"TileButton": ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"], "KeyButton": ["normal", "hover", "pressed", "hover_pressed", "disabled"],
	"DoneTile": ["disabled"], "ReadyTile": ["normal", "hover", "pressed", "disabled"], "OpenTile": ["disabled"], "GoalBoard": ["normal", "hover", "pressed", "disabled"], "GoalPlace": ["normal", "hover", "pressed", "focus"], "LockedTile": ["normal"],
	"ChosenTile": ["normal", "hover"], "ColumnField": ["panel"], "NeededRing": ["panel"], "RuneField": ["panel"], "PointSign": ["normal"], "CloseButton": ["normal", "hover", "pressed", "focus"],
	"TabButton": ["normal", "hover", "pressed", "hover_pressed", "focus"],
	"GoalCard": ["focus"], "GoalEdge": ["panel"],
	"HSlider": ["slider", "grabber_area", "grabber_area_highlight"], "ProgressBar": ["background", "fill"], "ThinBar": ["background", "fill"],
	"VScrollBar": ["scroll", "grabber", "grabber_highlight", "grabber_pressed"], "HScrollBar": ["scroll", "grabber", "grabber_highlight", "grabber_pressed"],
	"ItemList": ["panel", "selected", "hovered", "hovered_selected"], "HSeparator": ["separator"], "VSeparator": ["separator"],
	"LineEdit": ["normal", "focus"], "PanelContainer": ["panel"], "WindowFrame": ["panel"], "WindowHead": ["panel"], "TooltipPanel": ["panel"],
	"Slot": ["panel"], "SlotChosen": ["panel"], "SlotMagic": ["panel"], "SaveCard": ["panel"], "EmptyCard": ["panel"],
	"HudBoard": ["panel"], "HudCell": ["panel"], "HudNote": ["panel"], "HintBand": ["panel"], "RedCloth": ["panel"], "GoldCloth": ["panel"], "LifeBar": ["fill"], "GoldBar": ["fill"], "CountBar": ["background"],
	"KeyCap": ["normal"], "Ribbon": ["normal"],
}
const LABELS: Array[String] = ["Label", "TooltipLabel", "QuietLabel", "HelpLabel", "TitleLabel", "ColumnLabel", "HudLabel", "TileLabel", "TileNote", "BarLabel", "KeyCap", "PointSign"]

var _look: Theme


func before() -> void:
	_look = WindowFrame.look()


func test_every_type_brings_its_own_look() -> void:
	for type: String in STYLES:
		for style: String in STYLES[type]:
			assert_bool(_look.has_stylebox(style, type)).override_failure_message("%s/%s fehlt in theme.tres" % [type, style]).is_true()
	for type: String in LABELS:
		assert_bool(_look.has_color("font_color", type) or _look.has_font_size("font_size", type)).override_failure_message("%s fehlt in theme.tres" % type).is_true()
	assert_vector(_look.get_icon("grabber", "HSlider").get_size()).is_equal(Vector2(24, 24))  # sonst zeichnet Godot ihn 96 groß


func test_the_fonts_have_every_letter() -> void:
	var texts: String = "äöüÄÖÜß„“–…·×°”’" + FileAccess.get_file_as_string(Pseudo.TABLE) + "".join(Pseudo.DOUBLED.values())
	for path: String in ResourceLoader.list_directory("res://data"):
		texts += FileAccess.get_file_as_string("res://data/" + path)
	for path: String in _scripts("res://scripts/"):  # ohne Kommentare: Jeder andere Buchstabe kann in einem Text im Spiel stehen
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not line.strip_edges().begins_with("#"):
				texts += line.get_slice("  #", 0)
	var fonts: Array[Font] = [_look.default_font, _look.get_font("font", "Button"), _look.get_font("font", "TitleLabel")]
	var missing: Dictionary = {}
	for i: int in texts.length():
		for font: Font in fonts:
			if texts.unicode_at(i) > 32 and not font.has_char(texts.unicode_at(i)):
				missing[texts[i]] = true
	assert_array(missing.keys()).override_failure_message("Diese Zeichen fehlen in einer der drei Schriften: %s" % [missing.keys()]).is_empty()


func _scripts(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			result.append_array(_scripts(dir_path + entry))
		elif entry.ends_with(".gd"):
			result.append(dir_path + entry)
	return result


func test_every_button_is_easy_to_read() -> void:
	for type: String in ["Button", "ChoiceButton", "BlueButton", "TileButton", "KeyButton", "DoneTile", "ReadyTile", "OpenTile", "GoalBoard", "LockedTile", "ChosenTile", "DangerButton", "QuietButton", "TabButton"]:
		var button: Button = auto_free(Button.new())
		button.theme = _look
		button.theme_type_variation = type
		for state: String in BUTTON:
			var ground := button.get_theme_stylebox(state) as SharpBox
			if ground != null:  # ein Reiter, der nicht gewählt ist, liegt ohne Kasten auf dem Tuch
				_check(button.get_theme_color("font_color" if state == "normal" else "font_%s_color" % state), ground, "%s, %s" % [type, state])
	_check(_look.get_color("font_color", "TabButton"), _box("WindowHead"), "Reiter auf dem Tuch")


func test_every_color_is_easy_to_read_where_it_is_allowed() -> void:
	for color: Color in [WindowFrame.TEXT, WindowFrame.QUIET, WindowFrame.MISSING, WindowFrame.DONE, WindowFrame.GOLD]:
		for type: String in ["PanelContainer", "WindowFrame", "TooltipPanel", "Slot", "ColumnField", "HudBoard", "HudCell", "HudNote", "HintBand"]:
			_check(color, _box(type), "%s auf %s" % [color.to_html(false), type])
	for color: Color in [WindowFrame.TEXT, WindowFrame.GOLD]:
		_check(color, _box("WindowHead"), "%s auf dem Tuch" % color.to_html(false))
	for color: String in ["font_color", "font_placeholder_color", "caret_color"]:
		_check(_look.get_color(color, "LineEdit"), _look.get_stylebox("normal", "LineEdit"), "Eingabefeld, " + color)
	_check(WindowFrame.MISSING, _look.get_stylebox("disabled", "TileButton"), "Grund auf gesperrter Kachel")
	_check(WindowFrame.TEXT, _box("RedCloth"), "Warnung")
	_check(_look.get_color("font_color", "KeyCap"), _box("GoldCloth"), "Gutes auf dem goldenen Tuch")
	_check(_look.get_color("font_color", "KeyCap"), _look.get_stylebox("normal", "KeyCap"), "Taste")
	_check(_look.get_color("font_color", "Ribbon"), _look.get_stylebox("normal", "Ribbon"), "Fähnchen")
	_check(_look.get_color("font_color", "PointSign"), _look.get_stylebox("normal", "PointSign"), "blaues Fähnchen")


func _box(type: String) -> SharpBox:
	return _look.get_stylebox("panel", type) as SharpBox


## Kontrast nach WCAG zwischen Schrift und Bildmitte, so hell, wie das Theme sie tönt. Was durchscheint, liegt dabei auf der Wand des Fensters,
## sonst auf Weiß wie vor einer Wolke.
func _check(text: Color, ground: SharpBox, what: String) -> void:
	var image: Image = ground.texture.get_image()
	var wall: Image = null if ground.ground == null else ground.ground.get_image()
	var under: Color = Color.WHITE if wall == null else wall.get_pixelv(wall.get_size() / 2)
	var lights: Array[float] = [text.srgb_to_linear().get_luminance() + 0.05,
		under.blend(image.get_pixelv(image.get_size() / 2) * ground.tint).srgb_to_linear().get_luminance() + 0.05]
	assert_float(lights.max() / lights.min()).override_failure_message("%s: Kontrast nur %.1f" % [what, lights.max() / lights.min()]).is_greater_equal(4.5)
