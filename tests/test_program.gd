extends GdUnitTestSuite
## Version, Bericht für die Fehlersuche und Hinweis nach einem Absturz.

class Recorder extends Logger:
	var lines: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		lines.append(message)

	## ohne Datum und Uhrzeit
	func texts() -> Array:
		return lines.map(func(line: String) -> String: return line.get_slice("] ", 1).strip_edges())


const FOLDER: String = "user://test_reports"
const LAST: String = "bericht2026-12-24T10.00.00.log"


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)


func after_test() -> void:
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
	Program.crash_report = ""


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


## Der Name des Spiels steht nur in project.godot: Nur so ist er an einer Stelle geändert, auch in Programmdatei und Anleitung.
func test_the_name_of_the_game_stands_in_one_place() -> void:
	var places: Array[String] = []
	var folders: Array[String] = ["res://scripts", "res://scenes", "res://data", "res://assets", "res://tests", "res://tools"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for inner: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(inner))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["gd", "tscn", "tres", "json", "po", "txt", "cfg", "sh", "bat", "py", "gdshader", "gdshaderinc"]:
				var text: String = FileAccess.get_file_as_string(folder.path_join(file))
				if text.containsn(Program.title()) or text.containsn(Program.title().replace(" ", "")):
					places.append(folder.path_join(file))
	assert_array(places).is_empty()
