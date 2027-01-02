class_name Program
extends Node
## Das Programm selbst: Versionsnummer, Bericht für die Fehlersuche und sauberes Beenden.
## Den Bericht schreibt Godot (project.godot, debug/file_logging): je Start eine Datei mit allem, was print und Fehlermeldungen
## ausgeben, sofort auf die Platte. Die letzten fünf bleiben. Fehlt am Ende FINISHED, ist das Spiel abgestürzt oder wurde
## abgeschossen. Nichts davon verlässt den PC.
## Kein Autoload: der Knoten entsteht mit dem Startbildschirm und merkt, wenn das Spiel normal endet.

const FINISHED: String = "=== Normal beendet ==="

static var demo: bool = OS.has_feature("probe")  ## die kostenlose Probefassung (tools/bauen.sh probe). Nur hier gefragt: Tests und Drehbücher schalten hier um
static var script_errors: int = 0  ## Fehler in unseren Skripten seit dem Start (zählt Brake)
static var crash_report: String = ""  ## Bericht des letzten Laufs, wenn der nicht normal endete; "" sonst und sobald eine Partie beginnt
static var _node: Program


## Vom Startbildschirm: beim ersten Mal den Bericht beginnen und nachsehen, wie der letzte Lauf endete.
static func start(tree: SceneTree) -> void:
	if is_instance_valid(_node):
		return
	_node = Program.new()
	tree.root.add_child.call_deferred(_node)
	var brake := Brake.new()
	OS.add_logger(brake)
	var minute := Timer.new()
	minute.wait_time = 60.0
	minute.autostart = true
	minute.timeout.connect(brake.reopen)
	_node.process_mode = Node.PROCESS_MODE_ALWAYS  # auch im Esc-Menü
	_node.add_child(minute)
	note("%s, Version %s%s" % [title(), version(), ", Probefassung" if demo else ""])
	note("%s %s, Grafikkarte: %s (%s)" % [OS.get_name(), OS.get_version_alias(), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version()])
	crash_report = unfinished_report(String(ProjectSettings.get_setting("debug/file_logging/log_path")).get_base_dir())
	if not crash_report.is_empty():
		note("Der letzte Lauf endete nicht normal: %s" % crash_report.get_file())
	if OS.get_cmdline_user_args().has(Benchmark.SWITCH):
		tree.root.add_child.call_deferred(Benchmark.new())


## In der Testfassung hängt Godot „(DEBUG)“ an den Fenstertitel: beim Start und bei jedem Wechsel der Sprache. Diese Meldung geht
## erst ans Fenster, dann an diesen Knoten.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		DisplayServer.window_set_title(title())


func _exit_tree() -> void:
	note(FINISHED)


## Name des Spiels. Er steht nur in project.godot, auch Programmdatei und Anleitung bekommen ihn von dort (tools/bauen.sh).
static func title() -> String:
	return ProjectSettings.get_setting("application/config/name")


## Aus project.godot; tools/bauen.sh setzt Datum und Kennung des Commits ein, z. B. „0.1 vom 24.12.2026 (9de1bfc)“.
static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "?"))


## Dasselbe für den Spieler, in seiner Sprache. Im Bericht und im Spielstand steht version().
static func shown_version() -> String:
	return GameData.dated(version().replace(" vom ", GameData.say(" vom ")).replace("(Entwicklung)", GameData.say("(Entwicklung)"))) \
		+ (GameData.say(" · Probefassung") if demo else "")


## Eine Zeile mit Datum und Uhrzeit in den Bericht.
static func note(text: String) -> void:
	print("[%s] %s" % [Time.get_datetime_string_from_system(false, true), text])


## Der Bericht des letzten Laufs, wenn er nicht normal endete, sonst "". Godot hat ihn beim Start schon mit Datum und Uhrzeit
## im Namen beiseitegelegt; nach FINISHED kommen höchstens noch Meldungen vom Aufräumen.
static func unfinished_report(folder: String) -> String:
	var newest: String = ""
	for file_name: String in DirAccess.get_files_at(folder):  # nach Namen sortiert, also nach der Zeit
		if file_name.begins_with("bericht2"):  # bericht2026-12-24T05.54.20.log
			newest = folder.path_join(file_name)
	if newest.is_empty():
		return ""
	var file := FileAccess.open(newest, FileAccess.READ)
	if file == null:
		return ""
	file.seek(maxi(0, file.get_length() - 65536))
	# Als Hex vergleichen: Schreiben zwei Fenster in denselben Bericht, stehen Nullen darin, und an der ersten endet ein Text.
	return "" if file.get_buffer(65536).hex_encode().contains(FINISHED.to_utf8_buffer().hex_encode()) else newest


## Beenden. Die Voxel-Engine stürzt dabei ab, wenn noch Gelände in Arbeit ist oder auf sein Freigeben wartet: Das räumt sie erst
## auf, wenn der Zeichner schon weg ist. Also die Szene entladen (damit nichts Neues dazukommt) und warten, bis nichts mehr ansteht.
static func quit(tree: SceneTree) -> void:
	var limit: int = Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < limit:
		tree.unload_current_scene.call_deferred()  # in jedem Bild: vielleicht erscheint gerade erst die Welt
		await tree.process_frame
		tree.auto_accept_quit = false  # ein zweiter Klick auf das X soll das Warten nicht abkürzen
		if tree.current_scene == null and VoxelEngine.get_stats()["tasks"].values().max() == 0:
			break
	tree.quit()


## Fehlerbremse für den Bericht: Ein Fehler in jedem Bild schriebe sonst etliche GB in der Stunde. Jede Minute geht sie wieder auf,
## damit auch ein späterer, anderer Fehler seine Spur hinterlässt. Program.note kommt immer an.
class Brake extends Logger:
	const PER_MINUTE: int = 300
	var _left: int = PER_MINUTE

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			Program.script_errors += 1
		_left -= 1
		if _left <= 0 and Engine.print_error_messages:
			Engine.print_error_messages = false
			Program.note("%d Fehlermeldungen: Weitere aus dieser Minute stehen nicht im Bericht." % PER_MINUTE)

	func reopen() -> void:
		_left = PER_MINUTE
		Engine.print_error_messages = true
