extends GdUnitTestSuite
## Version, Bericht für die Fehlersuche, Hinweis nach einem Absturz und Umzug aus dem Speicherordner mit dem früheren Namen.

class Recorder extends Logger:
	var lines: Array[String] = []
	var errors: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		lines.append(message)

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		errors.append(code + rationale)

	## ohne Datum und Uhrzeit
	func texts() -> Array:
		return lines.map(func(line: String) -> String: return line.get_slice("] ", 1).strip_edges())


const FOLDER: String = "user://test_reports"
const LAST: String = "bericht2026-12-24T10.00.00.log"
const FORMER: String = "user://test_former"  ## Speicherordner einer älteren Fassung, als das Spiel noch anders hieß
const NEW: String = "user://test_new"  ## … und der von heute
const SAVE: String = "res://tests/saves/mit_klasse_44min.sav"

var _former_dir: String = Program.former_dir


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	Program.dir = NEW
	Program.former_dir = FORMER


func after_test() -> void:
	for folder: String in [FOLDER, FORMER, NEW]:
		_remove(folder)
	Program.crash_report = ""
	Program.dir = "user://"
	Program.former_dir = _former_dir
	SaveGame.dir = "user://saves"
	Options.path = "user://options.cfg"
	Wins.path = "user://siege.cfg"


func _remove(folder: String) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for inner: String in DirAccess.get_directories_at(folder):
			_remove(folder.path_join(inner))
		for file: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)


func _write(file_name: String, content: PackedByteArray) -> void:
	var file := FileAccess.open(FOLDER.path_join(file_name), FileAccess.WRITE)
	file.store_buffer(content)
	file.close()


func test_only_an_unfinished_last_run_counts_as_crash() -> void:
	assert_str(Program.unfinished_report("user://gibt_es_nicht")).is_empty()
	_write("bericht.log", "der laufende".to_utf8_buffer())
	assert_str(Program.unfinished_report(FOLDER)).is_empty()  # erster Start: es gibt nur den laufenden
	var finished: PackedByteArray = ("Anfang\n[10:00:01] %s\nWARNING: 3 Sachen übrig\n" % Program.FINISHED).to_utf8_buffer()
	_write("bericht2026-12-23T18.00.00.log", "Anfang\nabgeschossen".to_utf8_buffer())
	_write(LAST, finished)
	assert_str(Program.unfinished_report(FOLDER)).is_empty()  # der vorletzte zählt nicht mehr
	_write(LAST, "Anfang\n[10:00:01] Gespeichert\n".to_utf8_buffer())
	assert_str(Program.unfinished_report(FOLDER)).is_equal(FOLDER.path_join(LAST))
	# Lange Berichte: gelesen wird nur das Ende. Abgeschnittene Umlaute und Nullen (zwei Fenster, ein Bericht) stören nicht.
	var long: PackedByteArray = "ä€".repeat(30000).to_utf8_buffer() + PackedByteArray([0, 255, 200, 10])
	_write(LAST, long + finished)
	assert_str(Program.unfinished_report(FOLDER)).is_empty()
	_write(LAST, long)
	assert_str(Program.unfinished_report(FOLDER)).is_equal(FOLDER.path_join(LAST))
	_write(LAST, PackedByteArray())
	assert_str(Program.unfinished_report(FOLDER)).is_equal(FOLDER.path_join(LAST))


## Der Bericht muss sofort auf der Platte sein, sonst fehlt nach einem Absturz gerade das Ende.
func test_reports_are_written_at_once() -> void:
	assert_bool(ProjectSettings.get_setting("application/run/flush_stdout_on_print")).is_true()
	assert_bool(ProjectSettings.get_setting("debug/file_logging/enable_file_logging.pc")).is_true()
	assert_str(ProjectSettings.get_setting("debug/file_logging/log_path").get_file()).is_equal("bericht.log")  # siehe unfinished_report


## Jede Meldung an den Spieler steht einmal darin, auch wenn sie in jedem Bild neu kommt. Der Bau-Hinweis nicht: Er ändert sich
## mit jedem Blick.
func test_messages_reach_the_report_once() -> void:
	var hud: Hud = auto_free((load("res://scenes/ui/hud.tscn") as PackedScene).instantiate())
	add_child(hud)
	var recorder := Recorder.new()
	OS.add_logger(recorder)
	for i: int in 3:
		hud.show_hint("Inventar voll")
	hud.show_hint("Lager bauen", INF)
	hud.show_hint("Gespeichert", 0.1)
	hud._process(0.2)  # ausgeblendet
	hud.show_hint("Gespeichert")  # fünf Minuten später
	hud.show_hint("")
	OS.remove_logger(recorder)
	assert_array(recorder.texts()).is_equal(["Inventar voll", "Gespeichert", "Gespeichert"])
	assert_str(recorder.lines[0]).starts_with("[20")  # Datum und Uhrzeit


## Ein Fehler in jedem Bild darf die Platte nicht füllen. Notizen kommen weiter an, sonst fehlte auch FINISHED. Nach einer Minute
## stehen wieder Fehler darin: Sonst hinterließe ein späterer Absturz keine Spur.
func test_too_many_errors_a_minute_leave_only_notes_in_the_report() -> void:
	var recorder := Recorder.new()
	OS.add_logger(recorder)
	var brake := Program.Brake.new()
	var before: int = Program.script_errors
	var quiet_after: Array[int] = []
	for minute: int in 2:
		for i: int in range(1, 311):
			var open: bool = Engine.print_error_messages
			brake._log_error("", "", 0, "", "", false, Logger.ERROR_TYPE_SCRIPT if i <= 10 else Logger.ERROR_TYPE_WARNING, [])
			if open and not Engine.print_error_messages:
				quiet_after.append(i)
		Program.note("Gespeichert")
		brake.reopen()
		assert_bool(Engine.print_error_messages).is_true()
	OS.remove_logger(recorder)
	assert_array(quiet_after).is_equal([300, 300])
	assert_array(recorder.texts().slice(0, 2)).is_equal(["300 Fehlermeldungen: Weitere aus dieser Minute stehen nicht im Bericht.", "Gespeichert"])
	assert_int(Program.script_errors - before).is_equal(20)  # Warnungen sind keine Fehler im Skript
	Program.script_errors = before


func _has_text(parent: Node, type: String, text: String) -> bool:
	return parent.find_children("*", type, true, false).any(func(node: Node) -> bool: return String(node.get("text")).begins_with(text))


func test_version_and_crash_hint_on_the_start_screen() -> void:
	assert_str(Program.version()).starts_with("0.")
	for crashed: bool in [true, false]:
		var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
		add_child(menu)
		Program.crash_report = FOLDER.path_join(LAST) if crashed else ""
		menu._show_home()
		assert_bool(_has_text(menu, "Label", "Version " + Program.version())).is_true()
		assert_bool(_has_text(menu, "Label", "Das Spiel wurde beim letzten Mal nicht normal beendet")).is_equal(crashed)
		assert_bool(_has_text(menu, "Button", "Bericht-Ordner öffnen")).is_equal(crashed)
		assert_bool(get_tree().auto_accept_quit).is_false()  # das X wartet auf die Voxel-Engine
		menu._start(1, "normal", false, "mage")  # nach einer Partie kommt der Hinweis nicht wieder
		assert_str(Program.crash_report).is_empty()
		menu.free()  # sonst startet gleich die Welt
		assert_bool(get_tree().auto_accept_quit).is_true()
	GameSession.slot = 0
	GameSession.class_id = ""


func test_version_in_the_pause_menu() -> void:
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	assert_bool(_has_text(menu, "Label", "Version " + Program.version())).is_true()
	GameSession.world_seed = 483921  # weiß erst die geladene Welt
	menu.visibility_changed.emit()
	GameSession.world_seed = 0
	assert_bool(_has_text(menu, "Label", "Version %s\nWelt 483921" % Program.version())).is_true()


func _put(file_path: String, content: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	assert_bool(SaveGame.write_file(file_path, content)).is_true()


## Was in einem Ordner liegt: Name -> Prüfzahl der Datei oder wieder so ein Verzeichnis.
func _content(folder: String) -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		result[file] = FileAccess.get_md5(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		result[inner] = _content(folder.path_join(inner))
	return result


## Mit der älteren Fassung ist gespielt worden. Ergebnis: was davon in den neuen Ordner gehört.
func _play_former() -> Dictionary:
	for file: String in ["slot_1_previous.sav", "slot_2.sav.tmp", "slot_3_replaced_12.sav"]:
		_put(FORMER.path_join("saves").path_join(file), PackedByteArray([0, 255, 13, 10, file.length()]))
	_put(FORMER.path_join("saves/slot_1.sav"), FileAccess.get_file_as_bytes(SAVE))
	_put(FORMER.path_join("options.cfg"), "[language]\nlocale=\"en\"".to_utf8_buffer())
	_put(FORMER.path_join("siege.cfg"), "mage=easy,hard".to_utf8_buffer())
	var wanted: Dictionary = _content(FORMER)
	for other: String in ["berichte/bericht.log", "shader_cache/licht/a.cache"]:
		_put(FORMER.path_join(other), "bleibt dort".to_utf8_buffer())
	return wanted


func test_the_first_start_takes_over_saves_and_settings() -> void:
	var wanted: Dictionary = _play_former()
	var former: Dictionary = _content(FORMER)
	var running: Program = Program._node
	Program._node = null
	Program.start(get_tree())
	assert_dict(_content(NEW)).is_equal(wanted)
	assert_dict(_content(FORMER)).is_equal(former)  # dort spielt eine ältere Fassung weiter
	# Unter diesen Namen sucht das Spiel sie auch.
	SaveGame.dir = SaveGame.dir.replace("user:/", NEW)
	Options.path = Options.path.replace("user:/", NEW)
	Wins.path = Wins.path.replace("user:/", NEW)
	assert_str(SaveGame.read_header(1).get("class", "")).is_not_empty()
	assert_str(GameData.load_game(GameData.SETTINGS_PATH)["language"]["locale"]).is_equal("en")
	assert_dict(Wins.all()).is_equal({"mage": ["easy", "hard"]})
	await get_tree().process_frame  # erst jetzt hängt der zweite Program-Knoten im Baum. Er geht wieder, samt seiner Fehlerbremse.
	OS.remove_logger((Program._node.get_child(0) as Timer).timeout.get_connections()[0]["callable"].get_object())
	Program._node.free()
	Program._node = running


func test_deleted_saves_do_not_come_back() -> void:
	_play_former()
	Program.take_over()
	for file: String in DirAccess.get_files_at(NEW.path_join("saves")):
		DirAccess.remove_absolute(NEW.path_join("saves").path_join(file))
	DirAccess.remove_absolute(NEW.path_join("options.cfg"))
	DirAccess.remove_absolute(NEW.path_join("siege.cfg"))
	Program.take_over()
	assert_dict(_content(NEW)).is_equal({"saves": {}})


## Auch wer dort noch nie gespeichert hat, bekommt seine Einstellungen einmal. Was die ältere Fassung danach speichert, bleibt dort.
func test_settings_alone_are_taken_over_once() -> void:
	_put(FORMER.path_join("options.cfg"), "[volume]\nmusic=0.1".to_utf8_buffer())
	var wanted: Dictionary = _content(FORMER)
	wanted["saves"] = {}
	Program.take_over()
	_play_former()
	Program.take_over()
	assert_dict(_content(NEW)).is_equal(wanted)


func test_nothing_happens_without_a_former_folder() -> void:
	var recorder := Recorder.new()
	OS.add_logger(recorder)
	Program.take_over()  # wer das Spiel erst unter dem neuen Namen kauft
	_put(FORMER.path_join("berichte/bericht.log"), "gestartet, aber nie gespielt".to_utf8_buffer())
	Program.take_over()
	_play_former()
	Program.former_dir = Program.folder_of("")  # so ist es, solange in project.godot kein former_name steht
	Program.take_over()
	OS.remove_logger(recorder)
	assert_str(Program.former_dir).is_empty()
	assert_bool(DirAccess.dir_exists_absolute(NEW)).is_false()
	assert_array(recorder.lines + recorder.errors).is_empty()
	assert_bool(_former_dir.is_empty()).is_equal(not ProjectSettings.has_setting("application/config/former_name"))


## Strom weg: Was halb kopiert ist, sieht nirgends wie ein ganzer Spielstand aus, und der nächste Start macht alles fertig.
func test_a_power_cut_in_between_leaves_no_half_save() -> void:
	var wanted: Dictionary = _play_former()
	_put(NEW.path_join("options.cfg"), FileAccess.get_file_as_bytes(FORMER.path_join("options.cfg")))
	for file: String in ["slot_1.sav", "slot_9.sav"]:  # den zweiten gibt es inzwischen auch dort nicht mehr
		_put(NEW.path_join("umzug").path_join(file), FileAccess.get_file_as_bytes(SAVE).slice(0, 5000))
	for saves_there: bool in [false, true]:
		if saves_there:
			_put(NEW.path_join("umzug/slot_1.sav"), PackedByteArray())
			DirAccess.remove_absolute(NEW.path_join("saves/slot_1.sav"))
		Program.take_over()
		assert_dict(_content(NEW)).is_equal(wanted)


## Lässt sich eine Datei nicht schreiben (Platte voll) oder nicht lesen, kommen die anderen trotzdem. Der nächste Start holt sie nach und lässt
## in Ruhe, was der Spieler inzwischen selbst gespeichert und eingestellt hat.
func test_what_did_not_work_follows_at_the_next_start() -> void:
	_put(FORMER.path_join("saves/slot_3.sav"), "von früher".to_utf8_buffer())
	var wanted: Dictionary = _play_former()
	var obstacle: String = NEW.path_join("umzug/slot_1.sav")  # wo die Kopie entstehen soll, ist ein Ordner im Weg
	DirAccess.make_dir_recursive_absolute(obstacle)
	var folder: DirAccess = DirAccess.open(FORMER.path_join("saves"))
	folder.rename("slot_3.sav", "../slot_3.sav")
	folder.create_link("/proc/sys/net/ipv4/route/flush", "slot_3.sav")  # erlaubt nur Schreiben
	var recorder := Recorder.new()
	OS.add_logger(recorder)
	Program.take_over()
	OS.remove_logger(recorder)
	assert_array(recorder.texts()).is_equal(
		["Aus dem früheren Speicherordner fehlt noch, der nächste Start holt es nach: saves/slot_1.sav, saves/slot_3.sav"])
	assert_array(DirAccess.get_files_at(NEW.path_join("saves"))).is_equal(["slot_1_previous.sav", "slot_2.sav.tmp", "slot_3_replaced_12.sav"])
	_put(NEW.path_join("options.cfg"), "[language]\nlocale=\"de\"".to_utf8_buffer())
	_put(NEW.path_join("saves/slot_1.sav"), "ein neues Spiel".to_utf8_buffer())
	wanted["options.cfg"] = FileAccess.get_md5(NEW.path_join("options.cfg"))
	wanted["saves"]["slot_1.sav"] = FileAccess.get_md5(NEW.path_join("saves/slot_1.sav"))
	DirAccess.remove_absolute(obstacle)
	folder.rename("../slot_3.sav", "slot_3.sav")
	Program.take_over()
	assert_dict(_content(NEW)).is_equal(wanted)


## Godot baut aus dem Namen selbst einen Ordner und ersetzt dabei Zeichen, die Windows dort nicht erlaubt.
func test_the_former_folder_is_the_one_godot_made() -> void:
	const SETTINGS: Array[String] = ["application/config/name", "application/config/use_custom_user_dir"]
	var real: Array = SETTINGS.map(func(setting: String) -> Variant: return ProjectSettings.get_setting(setting))
	for game: String in ["Dorf & Burg", " Dorf: \"Burg\" <1|2> / \\ * ? ", "Und dann..."]:
		ProjectSettings.set_setting(SETTINGS[0], game)
		ProjectSettings.set_setting(SETTINGS[1], false)
		var folder: String = OS.get_user_data_dir()
		for i: int in SETTINGS.size():
			ProjectSettings.set_setting(SETTINGS[i], real[i])
		assert_str(Program.folder_of(game)).is_equal(folder)


## Anleitung und Werkzeuge (tools/umgebung.sh) nennen den Ordner, in dem das Spiel wirklich speichert, und den früheren.
func test_the_guide_names_the_folder_of_the_game() -> void:
	var question: String = NEW.path_join("frage.sh")  # als Datei: Was in der Befehlszeile steht, wertet sonst erst noch eine zweite Shell aus
	_put(question, ". \"$1\"; echo \"$SPEICHER\"; echo \"$FRUEHER\"; echo @SPEICHER@ | sed \"$EINSETZEN\"".to_utf8_buffer())
	var output: Array = []
	OS.execute("bash", [question, "res://tools/umgebung.sh"].map(ProjectSettings.globalize_path), output)
	var lines: PackedStringArray = String(output[0]).split("\n")
	assert_str(OS.get_data_dir().path_join(lines[0])).is_equal(OS.get_user_data_dir())
	assert_str(lines[1]).is_equal(_former_dir.trim_prefix(OS.get_data_dir() + "/"))
	assert_str(lines[2]).is_equal(lines[0].replace("godot/", "Godot/").replace("/", "\\"))  # so heißt er unter Windows


## Der Name des Spiels steht nur in project.godot: Nur so ist er an einer Stelle geändert, auch in Programmdatei und Anleitung. Der frühere auch.
func test_the_name_of_the_game_stands_in_one_place() -> void:
	var names: Array = [Program.title(), ProjectSettings.get_setting("application/config/former_name", "")]
	names = names.filter(func(game: String) -> bool: return not game.is_empty())
	var places: Array[String] = []
	var folders: Array[String] = ["res://scripts", "res://scenes", "res://data", "res://assets", "res://tests", "res://tools"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for inner: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(inner))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["gd", "tscn", "tres", "json", "po", "txt", "cfg", "sh", "bat", "py", "gdshader", "gdshaderinc"]:
				var text: String = FileAccess.get_file_as_string(folder.path_join(file))
				if names.any(func(game: String) -> bool: return text.containsn(game) or text.containsn(game.replace(" ", ""))):
					places.append(folder.path_join(file))
	assert_array(places).is_empty()


func _icon_file(setting: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(str(ProjectSettings.get_setting("application/" + setting)))


## Windows nimmt an jeder Stelle eine andere Größe (24 in der Taskleiste, 256 als Kachel). Fehlt eine, sieht man dort eine verwaschene.
func test_the_symbol_comes_in_every_size() -> void:
	var file: PackedByteArray = _icon_file("config/windows_native_icon")
	var sizes: Array[int] = []
	for at: int in range(6, 6 + 16 * file.decode_u16(4), 16):
		var start: int = file.decode_u32(at + 12)
		var picture := Image.new()
		assert_int(picture.load_png_from_buffer(file.slice(start, start + file.decode_u32(at + 8)))).is_equal(OK)
		sizes.append(picture.get_width())
	assert_array(sizes).contains_exactly([16, 24, 32, 48, 64, 128, 256])
	var big := Image.new()
	assert_int(big.load_png_from_buffer(_icon_file("config/icon"))).is_equal(OK)
	assert_int(big.get_width()).is_equal(512)


## Vom Startbild zum Hauptmenü darf es nicht blitzen: dieselben Farben oben, unten und in den Balken daneben.
func test_the_boot_picture_has_the_colours_of_the_menu() -> void:
	var boot := Image.new()
	assert_int(boot.load_png_from_buffer(_icon_file("boot_splash/image"))).is_equal(OK)
	var menu: TextureRect = auto_free(MainMenu.backdrop())
	var fade: Gradient = (menu.texture as GradientTexture2D).gradient
	var edge: float = 0.5 - 0.5 * boot.get_height() / boot.get_width()  # Der Verlauf ist quadratisch und füllt das breite Fenster: Zu sehen ist nur die Mitte
	var ground: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	for pair: Array in [[boot.get_pixel(0, 0), fade.sample(edge)], [boot.get_pixel(boot.get_width() - 1, boot.get_height() - 1), fade.sample(1.0 - edge)], [ground, fade.sample(0.5)]]:
		assert_bool(absf(pair[0].r - pair[1].r) + absf(pair[0].g - pair[1].g) + absf(pair[0].b - pair[1].b) < 0.02).override_failure_message("%s statt %s" % pair).is_true()
