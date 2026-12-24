class_name LoadingScreen
extends CanvasLayer
## Ladebild vom Klick auf dem Startbildschirm bis zum ersten Schritt. Solange es steht, hält die Welt an und baut nur Gelände. Es öffnet
## sich, sobald rund um die Figur fertiges Land steht, bis dorthin, wo der Dunst fast dicht ist: Danach taucht nichts mehr in Stücken auf.
## Zahlen: "loading" in data/settings.json.

const WIDTH: float = 640.0  ## der längste Satz unter den Zielen passt in eine Zeile
const COLUMN: float = 16.0  ## in so breiten Säulen wird das Gelände fertig
const HALF_HEIGHT: float = 48.0  ## so weit darüber und darunter muss es fertig sein

static var _node: LoadingScreen

var _config: Dictionary = GameData.load_game(GameData.SETTINGS_PATH)["loading"]
var _started: int = Time.get_ticks_msec()  ## echte Zeit: Ohne 3D-Bild laufen viel mehr Bilder je Sekunde als im Spiel
var _player: Player  ## fehlt, bis die Welt aufgebaut ist
var _terrain: VoxelTerrain
var _radius: float
var _away: bool = false  ## ein anderes Programm ist vorne
var _root := Control.new()
var _bar := ProgressBar.new()


static func is_open() -> bool:
	return is_instance_valid(_node)


## goal: das Ziel des Spielmodus, es steht unter dem Balken.
static func open(menu: Node, goal: String) -> void:
	if not is_open():
		_node = LoadingScreen.new()
		_node._build(goal)
		menu.add_child(_node)


## Löst sich vom Startbildschirm und überlebt so den Wechsel in die Welt.
static func outlive_menu() -> void:
	_node.reparent(_node.get_tree().root)


## Die Welt ist aufgebaut, es fehlt nur noch das Gelände. Ohne Ladebild (Tests, Leistungs-Probe) läuft sie gleich los.
static func wait_for(player: Player, terrain: VoxelTerrain, view_distance: float) -> void:
	if not is_open():
		return
	_node._player = player
	_node._terrain = terrain
	_node._radius = view_distance - float(_node._config["margin"])
	_node._started = Time.get_ticks_msec()  # das Aufbauen der Welt eben zählt nicht zur Wartezeit auf das Gelände
	terrain.process_mode = Node.PROCESS_MODE_ALWAYS
	player.get_tree().paused = true
	player.get_viewport().disable_3d = true  # dahinter sieht man nichts, und das Gelände wird schneller fertig


func _build(goal: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100  # über allem
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = load(Hud.THEME_PATH) as Theme
	add_child(_root)
	_root.add_child(MainMenu.backdrop())
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(MainMenu.title())
	_add_line(box, String(_config["text"]))
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 14.0
	box.add_child(_bar)
	_add_line(box, goal.replace(". ", ".\n"))  # je Satz eine Zeile, sonst bleibt oft ein einzelnes Wort übrig


func _add_line(box: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT


func _process(_delta: float) -> void:
	var seconds: float = (Time.get_ticks_msec() - _started) / 1000.0
	var share: float = _share(_radius) if is_instance_valid(_player) else 0.0
	_bar.value = maxf(_bar.value, share)
	# Langsamer PC: Nach einer Weile genügt das Land in der Nähe. Zuletzt öffnet es immer, damit niemand hier festsitzt.
	if share >= 1.0 or seconds >= float(_config["give_up"]) \
			or (share > 0.0 and seconds >= float(_config["seconds"]) and _share(float(_config["near"])) >= 1.0):
		set_process(false)
		_finish(seconds)


## Anteil der fertigen Säulen im Umkreis der Figur, 0 bis 1.
func _share(radius: float) -> float:
	var corner: Vector3 = _player.global_position - Vector3(radius, HALF_HEIGHT, radius)
	var count: int = ceili(2.0 * radius / COLUMN)
	var done: int = 0
	for x: int in count:
		for z: int in count:
			done += int(_terrain.is_area_meshed(AABB(corner + Vector3(x, 0, z) * COLUMN, Vector3(COLUMN, 2.0 * HALF_HEIGHT, COLUMN))))
	return float(done) / (count * count)


func _finish(seconds: float) -> void:
	_bar.value = 1.0
	get_viewport().disable_3d = false
	for i: int in 3:  # die ersten 3D-Bilder dauern am längsten, die Grafikkarte richtet sich ein: noch verdeckt zeichnen
		await get_tree().process_frame
	_node = null
	Program.note("Ladebild zu, Gelände nach %.1f s fertig" % seconds)
	if is_instance_valid(_player):
		_terrain.process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().paused = false
		if _away:  # die Figur wartet jetzt im Esc-Menü, wie sonst beim Wechsel zu einem anderen Programm
			await get_tree().create_timer(0.1).timeout
			if is_instance_valid(_player):
				_player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var fade: Tween = create_tween()
	fade.tween_property(_root, "modulate:a", 0.0, float(_config["fade"]))
	fade.tween_callback(queue_free)
