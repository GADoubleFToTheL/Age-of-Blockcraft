class_name Hud
extends CanvasLayer
## Anzeige im Spiel. Oben links die Dorf-Tafel, oben in der Mitte der Kompass und darunter Tücher für Angriff, Portale und Aufstieg, unten die
## Figur mit ihrer Schnellleiste, in der Karte statt ihrer das Bau-Brett. Dazu Hinweise und die Fenster. Jeder Teil hat seine eigene Datei; hier
## steht, wann was zu sehen ist.

signal building_chosen(id: String)
signal _cleared  ## das letzte offene Fenster ist zu

const HINT_SECONDS: float = 2.0
const NEWS_SECONDS: float = 4.0  ## ab so lang ist eine Meldung eine Nachricht und geht nicht verloren; kürzer antwortet sie auf einen Klick
const HELLO_SECONDS: float = 10.0  ## so lange steht die Begrüßung des Volks nebenan
const LEVEL_SECONDS: float = 5.0  ## so lange hängt das Tuch zum Aufstieg, dann blendet es aus
const CAMP_SECONDS: float = 3.0  ## so lange nach einem Treffer gilt dein Hauptlager als angegriffen
const HERE: int = 10  ## näher sind Angreifer schon da, dann sagt eine Entfernung nichts mehr
const HOME: float = 40.0  ## erst ab so vielen Blöcken zeigt der Kompass zu ihm: Näher siehst du es selbst
const CLOCK_SIZE: int = 20  ## Schrift der Uhr eines Portals …
const CLOCK_GROWS: Array[int] = [36, 28]  ## … und so groß wird sie zum Schluss, die eigene und die des Gegners
const CLOTHS_TOP: float = 63.0  ## die Tücher hängen am Kompass; ist er hinter einem Fenster weg, rückt die Warnung an den Bildrand

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _buildings: Dictionary
var _village: Village
var _hint_time_left: float = 0.0
var _standing_hint: String = ""  ## der Hinweis, der stehen bleibt (beim Bauen); eine kurze Meldung verdrängt ihn nur für ihre Zeit
var _waiting: Array[Dictionary] = []  ## Nachrichten, die noch keiner gelesen hat; die vorderste steht gerade da oder kommt als nächste
var _level_fade: Tween  ## blendet die Meldung über den Aufstieg wieder aus
var _banner: AgeBanner  ## Feier zum neuen Zeitalter, solange sie läuft
var _ages: Array[Dictionary] = []  ## Zeitalter, die danach noch gefeiert werden
var _hero: Hero  ## null: ohne Klasse
var _tells_point: bool = false  ## auf dem Tuch zur neuen Stufe steht auch der freie Klassenpunkt
var _is_clear: bool = true  ## kein Fenster ist offen, alles ist zu sehen (_clear_behind_windows)
var _camp_was_hit: bool = false  ## in diesem Angriff haben sie dein Hauptlager schon getroffen
var hello: String = ""  ## Begrüßung des Volks nebenan, bis sonst nichts Großes dasteht
var finds: Finds  ## setzt die Welt; null in der Welt von früher
var stock_window: StockWindow  ## Dorf-Vorrat am Lager; baut sich selbst auf
var end_window: EndWindow  ## Spielende; baut sich selbst auf
var pause_menu: PauseMenu  ## Esc-Menü; baut sich selbst auf

var _compass := Compass.new()
var _cloths := VBoxContainer.new()
var _raid_cloth := WarningCloth.new(preload("res://assets/ui/raid.png"))  ## Angriff; hängt auch über den Fenstern
var _foe_cloth := WarningCloth.new(preload("res://assets/icons/buildings/great_portal.png"))  ## das Portal des Gegners läuft
var _portal_cloth := WarningCloth.new(preload("res://assets/icons/buildings/great_portal.png"), true)  ## das eigene
var _level_cloth := WarningCloth.new(preload("res://assets/ui/bud.png"), true)
var _hint := HintBand.new()
var _interact_hint := HintBand.new()  ## unter dem Fadenkreuz
var _hero_bar := HeroBar.new()
var _build_board := BuildBoard.new()

@onready var _mining_bar: ProgressBar = $MiningBar
@onready var _attack_bar: ProgressBar = $AttackBar
@onready var _village_panel: VillagePanel = $VillagePanel
@onready var _bottom: VBoxContainer = $Bottom
@onready var inventory_window: InventoryWindow = $InventoryWindow
@onready var research_tree: ResearchTree = $ResearchTree
@onready var magic_tree: ResearchTree = $MagicTree
@onready var class_tree: ResearchTree = $ClassTree
@onready var convert_window: ConvertWindow = $ConvertWindow
@onready var enchant_window: EnchantWindow = $EnchantWindow
@onready var train_window: TrainWindow = $TrainWindow


## Ein Aussehen für alles, was die Anzeige enthält – auch für später angehängte Fenster.
## Erst hier geladen (nicht als Projekt-Einstellung), damit das Projekt beim allerersten Öffnen ohne Fehler startet.
func _ready() -> void:
	var look: Theme = WindowFrame.look()
	for child: Node in get_children():
		_apply_look(child, look)
	child_entered_tree.connect(_apply_look.bind(look))
	_add_behind_windows(_compass)
	_cloths.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloths.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cloths.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cloths.offset_top = CLOTHS_TOP
	_cloths.add_theme_constant_override("separation", 0)
	_raid_cloth.z_index = 1
	for cloth: WarningCloth in [_raid_cloth, _foe_cloth, _portal_cloth, _level_cloth]:
		_cloths.add_child(cloth)
	_add_behind_windows(_cloths)
	_interact_hint.visible = false
	_interact_hint.set_anchors_preset(Control.PRESET_CENTER)
	_interact_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_interact_hint.offset_top = 34.0
	_add_behind_windows(_interact_hint)
	_hint.visible = false
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_build_board.visible = false
	for part: Control in [_build_board.about, _hint, _hero_bar, _build_board]:
		_bottom.add_child(part)
	get_tree().process_frame.connect(_clear_behind_windows)  # nicht _process: Das steht im Esc-Menü still


func _add_behind_windows(part: Control) -> void:
	add_child(part)
	move_child(part, _bottom.get_index())


func _apply_look(child: Node, look: Theme) -> void:
	if child is Control:
		(child as Control).theme = look


func setup(inventory: Inventory, items: Dictionary, buildings: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_buildings = buildings
	_hero_bar.setup(inventory, items, enchantments)
	_build_board.setup(buildings, items, inventory)
	_build_board.chosen.connect(building_chosen.emit)
	inventory.changed.connect(_build_board.refresh)
	inventory_window.setup(inventory, items, enchantments)


func set_health(health: float, max_health: float) -> void:
	_hero_bar.set_health(health, max_health)


## Kleine Zeile auf der Dorf-Tafel, solange das Spiel nicht speichern kann.
func show_unsaved(on: bool) -> void:
	_village_panel.show_unsaved(on)


func set_mining_progress(progress: float) -> void:
	_mining_bar.visible = progress > 0.0
	_mining_bar.value = progress


## Kleine Anzeige unter dem Fadenkreuz, während sich der nächste Schlag auflädt (1.0 = volle Kraft: ausgeblendet).
func set_attack_charge(charge: float) -> void:
	_attack_bar.visible = charge < 1.0 and $Crosshair.visible  # nicht in der Kartenansicht
	_attack_bar.value = charge


## Hinweis unten einblenden; seconds = INF bleibt stehen, leerer Text blendet aus. Tasten stehen darin als Platzhalter ({interact}).
## Eine Nachricht (ab NEWS_SECONDS) steht sofort da. Verdrängt etwas anderes sie, bevor die halbe Zeit um ist, kommt sie danach noch einmal.
## Ist ein Fenster offen, wartet alles samt Ton, bis es zu ist. Was auf einen Klick im Fenster antwortet, gehört darum in dessen Fußzeile.
func show_hint(text: String, seconds: float = HINT_SECONDS, picture: Texture2D = null, sound: String = "") -> void:
	var is_open: bool = _is_window_open()
	if text.is_empty() or seconds == INF or (seconds < NEWS_SECONDS and not is_open):
		_say(text, seconds, picture, sound)
	elif not _waiting.any(func(other: Dictionary) -> bool: return other["text"] == text):
		_waiting.insert(_waiting.size() if is_open else 0, {"text": text, "seconds": seconds, "picture": picture, "sound": sound})
		if not is_open:
			_say_waiting()


func _say(text: String, seconds: float, picture: Texture2D = null, sound: String = "") -> void:
	if not sound.is_empty():
		Sounds.ui(sound)
	if text.is_empty() or seconds == INF:
		_standing_hint = text
	var before: String = _hint.text
	_hint.say(text, picture)
	# In den Bericht: jede Meldung einmal. Manche kommen in jedem Bild neu, der Bau-Hinweis (INF) ändert sich mit jedem Blick.
	if not text.is_empty() and seconds < INF and (_hint.text != before or not _hint.visible):
		Program.note(_hint.text)
	_hint.visible = not text.is_empty()
	_hint_time_left = seconds if _hint.visible else 0.0


## Die vorderste Nachricht. Kommt sie noch einmal, dann ohne Ton.
func _say_waiting() -> void:
	var next: Dictionary = _waiting[0]
	_say(next["text"], next["seconds"], next["picture"], next["sound"])
	next["shown"] = _hint.text
	next["sound"] = ""


## Auch Esc-Menü, Einstellungen, Spielende oder eine Rückfrage.
func _is_window_open() -> bool:
	return get_tree().get_nodes_in_group(WindowFrame.GROUP).any(func(frame: WindowFrame) -> bool: return frame.is_visible_in_tree())


## Die eine Regel für alles am Bildrand: Ist ein Fenster offen, gehört ihm der Bildschirm. Danach ist alles wieder an seinem Platz. Nur die
## Warnung vor einem Angriff hängt immer da, und der Kasten „Nächster Schritt“ richtet sich nach dem Fenster (GuideCard). Ohne Fenster ist
## nur weg, was das Banner zum neuen Zeitalter anschneidet. Nicht mit modulate: Damit blenden sich manche Teile selbst aus.
func _clear_behind_windows() -> void:
	var was_clear: bool = _is_clear
	_is_clear = not _is_window_open()
	if was_clear and not _is_clear:
		_build_board.point_at("")  # der Kasten zur Baukachel stünde sonst nach dem Schließen wieder da, auch wenn die Maus längst woanders ist
	_cloths.offset_top = CLOTHS_TOP if _is_clear else 2.0
	var taken := Rect2()
	if _banner != null:
		_show_part(_banner, _is_clear)
		taken = _banner.get_global_rect()
	for part: Control in _parts():
		_show_part(part, _is_clear and not taken.intersects(part.get_global_rect()))
	if _is_clear and not was_clear:
		_cleared.emit()


## Alles, was hinter einem Fenster verschwindet. Die Warnung vor einem Angriff gehört nicht dazu.
func _parts() -> Array[Control]:
	return [_village_panel, _compass, _foe_cloth, _portal_cloth, _level_cloth, $Crosshair/Plus, _interact_hint, _hint, _build_board, _build_board.about,
		_hero_bar.bars, _hero_bar.belt, _hero_bar.portrait, _hero_bar.skills]


## Unsichtbar heißt auch: Klicks gehen hindurch, und was sich von selbst ausblendet, wartet damit.
func _show_part(part: Control, on: bool) -> void:
	part.visibility_layer = int(on)
	part.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED
	part.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Kleiner Hinweis unter dem Fadenkreuz, z. B. „E: Schmiede benutzen“; leer blendet ihn aus.
## Eigener Streifen, damit er „Ziel geschafft: …“ im normalen Hinweis nicht überschreibt.
func show_interact_hint(text: String) -> void:
	_interact_hint.say(text)
	_interact_hint.visible = not text.is_empty()


## Auswahlrahmen in der Kartenansicht; leeres Rechteck blendet ihn aus.
func show_selection_box(rect: Rect2) -> void:
	var box: ReferenceRect = $SelectionBox
	box.visible = rect.has_area()
	box.position = rect.position
	box.size = rect.size


## Was ein Gebäude bringt: "description" aus buildings.json, die Zahlen dazu aus denselben Daten.
static func about_text(data: Dictionary, items: Dictionary, village: Village = null) -> String:
	var work: Dictionary = data.get("recipe", data.get("convert", {}))
	var points: float = float(data.get("research_per_second", 0.0))
	return String(data.get("description", "")).format({
		"places": int(data.get("population", 0)), "people": (data.get("spawns", []) as Array).size(),
		"points": roundi((points if village == null else village.stat("research_speed", points)) * 60.0), "range": roundi(float(data.get("attack_range", 0.0))),
		"input": BuildMode.cost_text(work.get("input", {}), items), "output": BuildMode.cost_text(work.get("output", {}), items),
		"or": BuildMode.cost_text(work.get("or", {}), items), "keep": BuildMode.cost_text(work.get("keep", {}), items),
		"near_camp": int(data.get("near_camp", 0)),
		"seconds": roundi(float(work.get("seconds", 0.0)))})


## Kartenansicht: Fadenkreuz und die Figur aus, das Bau-Brett an, Bedienung als Hinweis (keine Nachricht: Er soll nicht wiederkommen).
func set_map_mode(on: bool) -> void:
	$Crosshair.visible = not on
	_hero_bar.set_map_mode(on)
	_build_board.visible = on
	_build_board.refresh()
	_hint.reparent(_cloths if on else _bottom, false)  # über dem Bau-Brett läge die Meldung auf dem Dorf
	if not on:
		_bottom.move_child(_hint, _hero_bar.get_index())
	show_interact_hint("")
	set_mining_progress(0.0)
	set_attack_charge(1.0)
	_say("Kartenansicht – {move_forward}/{move_left}/{move_back}/{move_right}: verschieben, {map_zoom_in}/{map_zoom_out}: zoomen, "
		+ "{map_rotate_left}/{map_rotate_right}: drehen, {map_view}: zurück, Klick auf ein Gebäude: bedienen" if on else "", 4.0)


func show_village(village: Village) -> void:
	_village = village
	_village_panel.show_village(village, _items)
	_build_board.show_village(village)
	if village.research != null:
		research_tree.setup(village, _inventory, _items)
		magic_tree.setup(village, _inventory, _items)
		village.research.milestone.connect(func(title: String, points: int) -> void:
			show_hint(GameData.say("Ziel geschafft: %s! +%d Forschungspunkte") % [title, points], 4.0, null, "milestone"))
	var recipes: Dictionary = GameData.load_game(GameData.RECIPES_PATH)
	inventory_window.setup_crafting(recipes, _buildings, village.research, village)
	inventory_window.hint.connect(show_hint.bind(NEWS_SECONDS))
	convert_window.setup(village, _inventory, _items)
	enchant_window.setup(village, _inventory, _items, _enchantments, _picture_of("enchanting"))
	train_window.setup(village, _inventory, _items, GameData.load_game(GameData.UNITS_PATH))
	stock_window = StockWindow.new()
	add_child(stock_window)
	stock_window.setup(village, _inventory, _items, recipes, _picture_of("stock"))
	end_window = EndWindow.new()
	add_child(end_window)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)


## Bild des Gebäudes, das dieses Fenster öffnet ("opens" in buildings.json), für den Fensterkopf.
func _picture_of(opens: String) -> Texture2D:
	for data: Dictionary in _buildings.values():
		if data.get("opens") == opens:
			return ItemSlot.icon_of(data)
	return null


## Klasse der Figur: Bild, Stufe, Energie und Fähigkeiten unten, Fenster (Taste K), Meldung beim Aufstieg. Nach show_village aufrufen.
func show_hero(player: Player) -> void:
	inventory_window.show_hero(player.hero)
	if player.hero.class_id.is_empty():
		return
	_hero_bar.show_hero(player)
	class_tree.setup(_village, _inventory, _items, player.hero)
	_hero = player.hero
	_hero.level_up.connect(_show_level_up, CONNECT_DEFERRED)  # erst am Ende des Bildes: Ein Aufstieg bringt oft eine Stufe mit, bevor sein Banner da ist
	_hero.changed.connect(func() -> void:
		if _tells_point and _hero.points < 1.0:
			_level_cloth.hide())


## Kasten „Nächster Schritt“; ist die Einführung schon vorbei, kommt keiner. Nach show_village aufrufen.
func show_guide(guide: Guide) -> void:
	if not guide.done:
		var card := GuideCard.new()
		add_child(card)
		card.setup(guide, _village, _inventory)


## Feier zum neuen Zeitalter, age: sein Eintrag aus ages.json. Das Banner hängt hinter den Fenstern: Wer gleich weiterforscht, sieht den Baum.
## Kommt noch ein Zeitalter, bevor es eingerollt ist, folgt dessen Banner danach.
func show_age(age: Dictionary) -> void:
	if _banner != null:
		_ages.append(age)
		return
	_banner = AgeBanner.new(age)
	add_child(_banner)
	move_child(_banner, inventory_window.get_index())
	_banner.gone.connect(func() -> void:
		_banner = null
		if not _ages.is_empty():
			show_age(_ages.pop_front()))


## Eigenes Tuch statt show_hint: ein Meilenstein bringt oft Meldung und Aufstieg im selben Augenblick. Es hinge mitten auf dem Banner zum
## neuen Zeitalter und wartet samt Ton, bis es weg ist, hinter einem Fenster auch.
func _show_level_up(level: int) -> void:
	if _banner != null or _is_window_open():
		var free: Signal = _cleared if _banner == null else _banner.gone
		free.connect(func() -> void: _show_level_up(level), CONNECT_ONE_SHOT)  # nicht mit bind: Eine zweite Stufe hielte Godot für dieselbe Verbindung
		return
	Sounds.ui("level_up")
	_tells_point = _hero == null or _hero.points >= 1.0  # hinter einem Fenster kann er schon vergeben sein
	_level_cloth.say(GameData.say("Stufe %d erreicht! Neuer Klassenpunkt ({class_tree})" if _tells_point else "Stufe %d erreicht!") % level)
	Program.note(_level_cloth.text)
	_level_cloth.modulate.a = 1.0
	_level_cloth.visible = true
	if _level_fade != null:
		_level_fade.kill()
	_level_fade = _level_cloth.create_tween()
	_level_fade.tween_property(_level_cloth, "modulate:a", 0.0, 1.0).set_delay(LEVEL_SECONDS)
	_level_fade.tween_callback(_level_cloth.hide)


## Gebäude, die gerade gebaut werden dürfen (Zeitalter und Forschung), in der Reihenfolge von buildings.json.
static func buildable_ids(buildings: Dictionary, research: Research) -> Array[String]:
	var ids: Array[String] = []
	for building_id: String in buildings:
		if research == null or research.building_problem(buildings[building_id]).is_empty():
			ids.append(building_id)
	return ids


func _process(delta: float) -> void:
	if _hint_time_left > 0.0 and _hint.visibility_layer > 0:  # hinter einem Fenster wartet die Meldung, bis man sie lesen kann
		_hint_time_left -= delta
		if not _waiting.is_empty() and _hint.text == _waiting[0].get("shown") and _hint_time_left < _waiting[0]["seconds"] / 2.0:
			_waiting.pop_front()  # nach der halben Zeit gilt sie als gelesen
		_hint.visible = _hint_time_left > 0.0
		if not _hint.visible and not _standing_hint.is_empty():
			_say(_standing_hint, INF)
	if not hello.is_empty() and _is_clear and _banner == null and _waiting.is_empty() \
			and not (_hint.visible or _level_cloth.visible or _raid_cloth.visible):
		_waiting.append({"text": hello, "seconds": HELLO_SECONDS, "picture": _village.enemies[0].icon, "sound": ""})
		hello = ""
	if _is_clear and not _hint.visible and not _waiting.is_empty():
		_say_waiting()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_look_around(camera.get_parent_node_3d().global_position, -camera.global_basis.z)  # bei der Figur; in der Karte die Bildmitte


## Kompass und Tücher. Beides sagt dasselbe: Das Tuch, was los ist, der Kompass, wo.
func _look_around(here: Vector3, forward: Vector3) -> void:
	var marks: Array[Dictionary] = []
	var foe: Village = null if _village == null or _village.enemies.is_empty() else _village.enemies[0]
	if foe != null:
		if foe.icon != null:
			_raid_cloth.image.texture = foe.icon
		_warn_of_raid(foe.raid, here)
		if _raid_cloth.visible:
			marks.append({"name": GameData.say("Angriff"), "at": _nearest_raider(foe.raid, here).global_position, "picture": preload("res://assets/ui/raid.png")})
	marks.append_array(_show_portals(foe))
	var home: Building = _home_of(foe)
	if home != null:
		var beaten: bool = foe.leader == null and _village.counts.has("leader")  # ohne Lager und nach dem Sieg geht er von selbst
		marks.append({"name": foe.name + (GameData.say(" · Anführer besiegt") if beaten else ""), "at": home.global_position, "picture": foe.icon, "done": beaten})
		if foe.icon == null:
			marks[-1].merge({"picture": Compass.FLAG, "cloth": foe.cloth}, true)
	var find: Building = null if finds == null else finds.nearest(here)
	if find != null:
		marks.append({"name": find.data["name"], "at": find.global_position, "picture": preload("res://assets/ui/chest.png")})
	var camp: Building = null if _village == null else _village.main_building
	if is_instance_valid(camp) and camp.global_position.distance_to(here) > HOME:
		marks.append({"name": camp.data["name"], "at": camp.global_position, "picture": Compass.FLAG, "cloth": _village.cloth})
	_compass.marks = marks
	_compass.show_from(here, forward)


## Das Hauptlager; steht keins mehr, irgendein Gebäude (Ziel „alle Gebäude“); null = nichts mehr da.
static func _home_of(village: Village) -> Building:
	if village == null:
		return null
	if is_instance_valid(village.main_building):
		return village.main_building
	return null if village.buildings.is_empty() else village.buildings[0] as Building


static func _nearest_raider(raid: Array[Node3D], from: Vector3) -> Node3D:
	return Combat.nearest(raid.filter(func(soldier: Variant) -> bool: return Combat.is_alive(soldier)), from, INF)


## Hängt da, solange Angreifer unterwegs sind: wie viele noch leben und wie weit der nächste weg ist, bis er da ist. Schlagen sie auf dein Hauptlager ein, steht
## statt der Zahl das da, denn fällt es, ist oft das Spiel verloren. Die Alarmglocke läutet, wenn das Tuch erscheint (auch nach dem Laden mitten in
## einem Angriff), und noch einmal beim ersten Treffer am Hauptlager.
func _warn_of_raid(raid: Array[Node3D], from: Vector3) -> void:
	var count: int = raid.filter(func(soldier: Variant) -> bool: return Combat.is_alive(soldier)).size()
	if count > 0:
		var offset: Vector3 = _nearest_raider(raid, from).global_position - from
		var blocks: int = roundi(Vector2(offset.x, offset.z).length())
		var camp: Building = null if _village == null else _village.main_building
		var is_hit: bool = is_instance_valid(camp) and camp.health < camp.max_health and camp.calm < CAMP_SECONDS
		_raid_cloth.say(GameData.say("Hauptlager in Gefahr!") if is_hit
			else GameData.say("Angriff! %d %s") % [count, GameData.say("Soldat" if count == 1 else "Soldaten")],
			"" if blocks < HERE else "%d %s" % [blocks, GameData.say("Blöcke")])
		if not _raid_cloth.visible or is_hit and not _camp_was_hit:
			Sounds.ui("raid")
			Program.note("%s (%d)" % [_raid_cloth.text, blocks])
		_camp_was_hit = _camp_was_hit or is_hit
	else:
		_camp_was_hit = false
	_raid_cloth.visible = count > 0


## Hängt da, solange die Uhr eines Portals läuft; beim Gegner läutet dazu die Alarmglocke, auch nach dem Laden. Der Name des Volkes in Klammern
## passt in der Einzahl wie in der Mehrzahl. Ergebnis: ihre Zeichen für den Kompass.
func _show_portals(foe: Village) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var portals: Array[Portal] = [null if foe == null else Portal.running(foe), null if _village == null else Portal.running(_village)]
	if portals[0] != null and not _foe_cloth.visible:
		Sounds.ui("raid")
	for i: int in 2:
		var portal: Portal = portals[i]
		var cloth: WarningCloth = [_foe_cloth, _portal_cloth][i]
		cloth.visible = portal != null
		if portal == null:
			continue
		cloth.say("Portal" if i == 1 else GameData.say("Portal (%s)") % foe.name, Portal.clock(portal.left))
		var font_size: int = roundi(lerpf(CLOCK_SIZE, CLOCK_GROWS[1 - i], Portal.close(portal.left)))  # zum Schluss wächst sie, statt zu blinken
		if cloth.number.get_theme_font_size(&"font_size") != font_size:
			cloth.number.add_theme_font_size_override(&"font_size", font_size)
		var mark: Dictionary = {"name": GameData.say("Portal"), "at": portal.building.global_position, "picture": preload("res://assets/icons/buildings/great_portal.png")}
		marks.append(mark if i == 1 else mark.merged({"cloth": foe.cloth}))
	return marks
