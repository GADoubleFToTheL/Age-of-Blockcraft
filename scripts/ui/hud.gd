class_name Hud
extends CanvasLayer
## Anzeige im Spiel: Fadenkreuz, Abbau-Fortschritt, kurze Hinweise, Schnellleiste, Dorf-Vorrat und Inventar-Fenster.
## In der Kartenansicht: Gebäude-Leiste (eine Kachel je Eintrag in buildings.json) und Auswahlrahmen.

signal building_chosen(id: String)

const HINT_SECONDS: float = 2.0
const HELLO_SECONDS: float = 10.0  ## so lange steht die Begrüßung des Volks nebenan
const CLOCK_SIZE: int = 24  ## Schrift der Uhr eines Portals …
const CLOCK_GROWS: Array[int] = [40, 30]  ## … und so groß wird sie zum Schluss, die eigene und die des Gegners (seine Zeile ist lang)
const TILE := Vector2(112, 92)  ## Kachel der Gebäude-Leiste: Zehn passen auch bei der größten Oberfläche (1152 Punkte) in eine Reihe, und drei Preise wie 800, 60 und 200 passen hinein
const TILE_PICTURE: float = 48.0
const STOCK_COLUMNS: int = 7  ## so stehen alle 14 Rohstoffe in zwei Reihen
const STOCK_ICON: float = 32.0  ## kleiner sehen Erde und Holz gleich aus
const STOCK_COUNT_WIDTH: float = 44.0  ## vier Ziffern: Die Spalten springen nicht, wenn eine Zahl wächst
const STOCK_ENTRY: float = STOCK_ICON + 3.0 + STOCK_COUNT_WIDTH + 6.0  ## Bild, Zahl und die Lücken dahinter

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _slots: Array[ItemSlot] = []
var _hint_time_left: float = 0.0
var _standing_hint: String = ""  ## der Hinweis, der stehen bleibt (beim Bauen); eine kurze Meldung verdrängt ihn nur für ihre Zeit
var _village: Village
var _buildings: Dictionary
var _tiles: Dictionary[String, PictureButton] = {}  ## Gebäude-id -> Kachel in der Leiste
var _pointed: String = ""  ## Gebäude, auf dessen Kachel die Maus zeigt
var _about_cost: CostRow
var _stock_counts: Dictionary[String, Label] = {}  ## Gegenstand-id -> Zahl neben seinem Bild im Dorf-Vorrat

@onready var _mining_bar: ProgressBar = $MiningBar
@onready var _attack_bar: ProgressBar = $AttackBar
@onready var _hint: Label = $Bottom/Hint
@onready var _about: PanelContainer = $Bottom/About  ## Name, Preis und Nutzen des Gebäudes, auf dessen Kachel die Maus zeigt
@onready var _hotbar: HBoxContainer = $Bottom/Hotbar
@onready var _build_bar: HFlowContainer = $Bottom/BuildBar  ## bricht um, wenn die Kacheln nicht in eine Reihe passen
@onready var _age_label: Label = $TopLeft/Village/Age
@onready var _village_label: Label = $TopLeft/Village/People  ## Forschungspunkte (davor ihr Bild) und Leute
@onready var _stock: GridContainer = $TopLeft/Stock  ## Dorf-Vorrat: je Gegenstand ein Bild mit Zahl
@onready var _enemy_label: Label = $TopLeft/Enemy
@onready var _find_label: Label = $TopLeft/Find  ## wo der nächste Fund ist, bis seine Kiste offen ist
@onready var _portal_label: Label = $TopLeft/Portal  ## so lange muss das eigene Portal noch stehen …
@onready var _foe_portal_label: Label = $TopLeft/FoePortal  ## … und das des Gegners, mit Weg dorthin
@onready var _raid_label: Label = $Raid  ## Warnung vor einem Angriff: rechts neben der ersten Zeile, über den Fenstern und ihren Listen
@onready var _hero_label: Label = $TopLeft/Hero
@onready var _level_label: Label = $LevelUp
@onready var _health_bar: ProgressBar = $Bottom/HealthBar
@onready var _energy_bar: ProgressBar = $Bottom/EnergyBar  ## Energie für die Fähigkeiten; nur mit Klasse
@onready var inventory_window: InventoryWindow = $InventoryWindow
@onready var research_tree: ResearchTree = $ResearchTree
@onready var magic_tree: ResearchTree = $MagicTree
@onready var class_tree: ResearchTree = $ClassTree
@onready var convert_window: ConvertWindow = $ConvertWindow
@onready var enchant_window: EnchantWindow = $EnchantWindow
@onready var train_window: TrainWindow = $TrainWindow
var end_window: EndWindow  ## Spielende; baut sich selbst auf
var pause_menu: PauseMenu  ## Esc-Menü; baut sich selbst auf
var _ammo_label: Label  ## Munition der Schusswaffe in der Hand
var stock_window: StockWindow  ## Dorf-Vorrat am Lager; baut sich selbst auf
var _abilities: Abilities  ## der Figur; null = ohne Klasse
var finds: Finds  ## setzt die Welt; null in der Welt von früher
var _level_fade: Tween  ## blendet die Meldung über den Aufstieg wieder aus
var _banner: AgeBanner  ## Feier zum neuen Zeitalter, solange sie läuft
var _lines: Dictionary[Label, String] = {}  ## Zeile -> ihr Text mit Platzhaltern für Tasten (_write)
var _is_clear: bool = true  ## kein Fenster ist offen, alles ist zu sehen (_clear_behind_windows)
var hello: String = ""  ## Begrüßung des Volks nebenan, solange sie noch aussteht (_say_hello)
@onready var _interact_hint: Label = $InteractHint


## Ein Aussehen für alles, was die Anzeige enthält – auch für später angehängte Fenster.
## Erst hier geladen (nicht als Projekt-Einstellung), damit das Projekt beim allerersten Öffnen ohne Fehler startet.
func _ready() -> void:
	var look: Theme = WindowFrame.look()
	for child: Node in get_children():
		_apply_look(child, look)
	child_entered_tree.connect(_apply_look.bind(look))
	Options.start(get_tree()).changed.connect(_refresh_keys)
	get_viewport().size_changed.connect(_refresh_build_bar)
	get_tree().process_frame.connect(_clear_behind_windows)  # nicht _process: Das steht im Esc-Menü still


func _apply_look(child: Node, look: Theme) -> void:
	if child is Control:
		(child as Control).theme = look


func setup(inventory: Inventory, items: Dictionary, buildings: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	_buildings = buildings
	_about_cost = CostRow.new(20.0, 17, true)
	$Bottom/About/Lines/Head.add_child(_about_cost)
	_rebuild_build_bar()
	for i: int in inventory.hotbar_size:
		var slot := ItemSlot.new()
		_hotbar.add_child(slot)
		_slots.append(slot)
	_ammo_label = Label.new()
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_label.theme_type_variation = &"HudLabel"
	_hotbar.add_sibling(_ammo_label)
	_hotbar.get_parent().move_child(_ammo_label, _hotbar.get_index())  # direkt über die Schnellleiste
	inventory.changed.connect(_refresh)
	_refresh()
	inventory_window.setup(inventory, items, enchantments)


## Schreibt eine Zeile und setzt die Tasten ein (Controls.fill). Legt der Spieler sie um, während sie dasteht, stimmt sie danach wieder.
func _write(line: Label, text: String) -> void:
	_lines[line] = text
	line.text = Controls.fill(text)


func _refresh_keys(_settings: Dictionary) -> void:
	for line: Label in _lines:
		line.text = Controls.fill(_lines[line])


func set_health(health: float, max_health: float) -> void:
	_health_bar.max_value = max_health
	_health_bar.value = health


func set_mining_progress(progress: float) -> void:
	_mining_bar.visible = progress > 0.0
	_mining_bar.value = progress


## Kleine Anzeige unter dem Fadenkreuz, während sich der nächste Schlag auflädt (1.0 = volle Kraft: ausgeblendet).
func set_attack_charge(charge: float) -> void:
	_attack_bar.visible = charge < 1.0 and $Crosshair.visible  # nicht in der Kartenansicht
	_attack_bar.value = charge


## Hinweis unten einblenden; seconds = INF bleibt stehen, leerer Text blendet aus. Tasten stehen darin als Platzhalter ({interact}).
func show_hint(text: String, seconds: float = HINT_SECONDS) -> void:
	if text.is_empty() or seconds == INF:
		_standing_hint = text
	var before: String = _hint.text
	_write(_hint, text)
	# In den Bericht: jede Meldung einmal. Manche kommen in jedem Bild neu, der Bau-Hinweis (INF) ändert sich mit jedem Blick.
	if not text.is_empty() and seconds < INF and (_hint.text != before or not _hint.visible):
		Program.note(_hint.text)
	_hint.visible = not text.is_empty()
	_hint_time_left = seconds if _hint.visible else 0.0


## Die Begrüßung wartet, bis sonst nichts Großes dasteht. Verdrängt eine andere Meldung sie gleich wieder, kommt sie danach noch einmal:
## Als gelesen gilt sie nach der halben Zeit.
func _say_hello() -> void:
	if _hint.visible and _hint.text == hello:
		if _hint_time_left < HELLO_SECONDS / 2.0:
			hello = ""
	elif _is_clear and _banner == null and not (_hint.visible or _level_label.visible or _raid_label.visible):
		show_hint(hello, HELLO_SECONDS)


## Was ein offenes Fenster anschneidet, ist so lange unsichtbar: Sonst schauten halbe Buchstaben und Bilder dahinter hervor. Was frei daneben
## steht, bleibt, und alles behält seinen Platz. Nicht mit modulate: Damit blenden sich manche Teile selbst aus.
func _clear_behind_windows() -> void:
	var areas: Array[Rect2] = []
	for frame: WindowFrame in get_tree().get_nodes_in_group(WindowFrame.GROUP):
		if frame.is_visible_in_tree():
			areas.append_array(frame.areas())
	if _is_clear:
		if areas.is_empty():
			return
		_point_at("")  # der Kasten zur Baukachel stünde sonst nach dem Schließen wieder da, auch wenn die Maus längst woanders ist
	_is_clear = areas.is_empty()
	var parts: Array[Node] = get_children().filter(func(child: Node) -> bool:  # die Warnung vor einem Angriff liegt über den Fenstern
		return child is AgeBanner or child is Label and child != _raid_label)
	for box: Container in [$TopLeft, $Bottom, _stock, _hotbar, _build_bar]:
		parts.append_array(box.get_children())
	for part: Control in parts:
		if part not in [_stock, _hotbar, _build_bar]:  # dort zählt jedes Feld für sich
			var place: Rect2 = _place_of(part)
			_show_part(part, not areas.any(func(area: Rect2) -> bool: return area.intersects(place)))
	_show_part(_build_bar, not train_window.visible)  # dem Gebäude-Fenster macht sie ganz Platz


## Wo dieser Teil wirklich etwas zeigt.
func _place_of(part: Control) -> Rect2:
	var place: Rect2 = part.get_global_rect()
	if part in [_health_bar, _energy_bar] and _energy_bar.visible:  # nur zusammen: Einer allein sähe aus wie vergessen
		return _health_bar.get_global_rect().merge(_energy_bar.get_global_rect())
	if part is Label or part is HBoxContainer:  # über und unter der Schrift ist Luft
		place = place.grow_individual(0.0, -4.0, 0.0, -4.0)
	if part.get_parent() == _stock:  # hinter einer kurzen Zahl auch
		place.size.x -= STOCK_COUNT_WIDTH - minf(STOCK_COUNT_WIDTH, (part.get_child(1) as Label).get_minimum_size().x)
	return place


## Unsichtbar heißt auch: Klicks gehen hindurch.
func _show_part(part: Control, on: bool) -> void:
	part.visibility_layer = int(on)
	part.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED


## Kleiner Hinweis unter dem Fadenkreuz, z. B. „E: Schmiede benutzen“; leer blendet ihn aus.
## Eigenes Label, damit er „Ziel geschafft: …“ im normalen Hinweis nicht überschreibt.
func show_interact_hint(text: String) -> void:
	_write(_interact_hint, text)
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


## Kartenansicht: Fadenkreuz und Schnellleiste aus, Gebäude-Leiste an, Bedienung als Hinweis.
func set_map_mode(on: bool) -> void:
	$Crosshair.visible = not on
	_hotbar.visible = not on
	_ammo_label.modulate.a = 0.0 if on else 1.0
	_build_bar.visible = on
	_refresh_build_bar()
	show_interact_hint("")
	set_mining_progress(0.0)
	set_attack_charge(1.0)
	show_hint("Kartenansicht – {move_forward}/{move_left}/{move_back}/{move_right}: verschieben, {map_zoom_in}/{map_zoom_out}: zoomen, "
		+ "{map_rotate_left}/{map_rotate_right}: drehen, {map_view}: zurück, Klick auf ein Gebäude: bedienen" if on else "", 4.0)


func show_village(village: Village) -> void:
	_village = village
	_build_stock()
	village.changed.connect(_refresh_village)
	if village.research != null:
		village.research.changed.connect(_refresh_village)
		village.research.changed.connect(_rebuild_build_bar)
		research_tree.setup(village, _inventory, _items)
		magic_tree.setup(village, _inventory, _items)
		village.research.milestone.connect(func(title: String, points: int) -> void:
			Sounds.ui("milestone")
			show_hint(GameData.say("Ziel geschafft: %s! +%d Forschungspunkte") % [title, points], 4.0))
	inventory_window.setup_crafting(GameData.load_game(GameData.RECIPES_PATH), _buildings, village.research, village)
	inventory_window.hint.connect(show_hint)
	convert_window.setup(village, _inventory, _items)
	enchant_window.setup(village, _inventory, _items, _enchantments, _picture_of("enchanting"))
	train_window.setup(village, _inventory, _items, GameData.load_game(GameData.UNITS_PATH))
	stock_window = StockWindow.new()
	add_child(stock_window)
	stock_window.setup(village, _inventory, _items, _picture_of("stock"))
	end_window = EndWindow.new()
	add_child(end_window)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	_refresh_village()
	_rebuild_build_bar()


## Bild des Gebäudes, das dieses Fenster öffnet ("opens" in buildings.json), für den Fensterkopf.
func _picture_of(opens: String) -> Texture2D:
	for data: Dictionary in _buildings.values():
		if data.get("opens") == opens:
			return ItemSlot.icon_of(data)
	return null


## Klasse der Figur: Zeile oben links, Fenster (Taste K), Meldung beim Aufstieg, Energie und die Fähigkeiten rechts neben
## der Schnellleiste. Nach show_village aufrufen.
func show_hero(player: Player) -> void:
	var hero: Hero = player.hero
	if hero.class_id.is_empty():
		return
	_abilities = player.abilities
	_energy_bar.visible = true
	var gap := Control.new()
	gap.custom_minimum_size.x = 16.0
	_hotbar.add_child(gap)
	for i: int in Hero.ABILITY_SLOTS:
		var slot := AbilitySlot.new()
		slot.setup(player, i + 1)
		_hotbar.add_child(slot)
	class_tree.setup(_village, _inventory, _items, hero)
	_hero_label.visible = true
	var show_status := func(_settings: Dictionary = {}) -> void: _hero_label.text = hero.status_text()
	show_status.call()
	hero.changed.connect(show_status)
	Options.start(get_tree()).changed.connect(show_status)
	hero.level_up.connect(_show_level_up, CONNECT_DEFERRED)  # erst am Ende des Bildes: Ein Aufstieg bringt oft eine Stufe mit, bevor sein Banner da ist


## Kasten „Nächster Schritt“; ist die Einführung schon vorbei, kommt keiner. Nach show_village aufrufen.
func show_guide(guide: Guide) -> void:
	if not guide.done:
		var card := GuideCard.new()
		add_child(card)
		card.setup(guide, _village, _inventory)


## Feier zum neuen Zeitalter, age: sein Eintrag aus ages.json. Das Banner hängt hinter den Fenstern: Wer gleich weiterforscht, sieht den Baum.
func show_age(age: Dictionary) -> void:
	_banner = AgeBanner.new(age)
	add_child(_banner)
	move_child(_banner, inventory_window.get_index())
	var beside: Array[Label] = [_hero_label, _enemy_label, _find_label, _foe_portal_label]  # lang, wie sie sind, liefen sie sonst hinter das Tuch
	for line: Label in beside:
		line.modulate.a = 0.0
	_banner.gone.connect(func() -> void:
		_banner = null
		for line: Label in beside:
			line.modulate.a = 1.0)


## Eigene Zeile statt show_hint: ein Meilenstein bringt oft Meldung und Aufstieg im selben Augenblick. Sie stünde mitten auf dem Banner zum
## neuen Zeitalter und wartet samt Ton, bis es weg ist.
func _show_level_up(level: int) -> void:
	if _banner != null:
		_banner.gone.connect(func() -> void: _show_level_up(level))  # nicht mit bind: Eine zweite Stufe hielte Godot für dieselbe Verbindung
		return
	Sounds.ui("level_up")
	_write(_level_label, GameData.say("Stufe %d erreicht! Neuer Klassenpunkt ({class_tree})") % level)
	Program.note(_level_label.text)
	_level_label.modulate.a = 1.0
	_level_label.visible = true
	if _level_fade != null:
		_level_fade.kill()
	_level_fade = create_tween()
	_level_fade.tween_property(_level_label, "modulate:a", 0.0, 1.0).set_delay(5.0)
	_level_fade.tween_callback(_level_label.hide)


## Gebäude, die gerade gebaut werden dürfen (Zeitalter und Forschung), in der Reihenfolge von buildings.json.
static func buildable_ids(buildings: Dictionary, research: Research) -> Array[String]:
	var ids: Array[String] = []
	for building_id: String in buildings:
		if research == null or research.building_problem(buildings[building_id]).is_empty():
			ids.append(building_id)
	return ids


## Eine Kachel je baubarem Gebäude; neu nur, wenn sich die Auswahl ändert (z. B. nach dem Aufstieg).
func _rebuild_build_bar() -> void:
	var ids: Array[String] = buildable_ids(_buildings, _village.research if _village != null else null)
	if ids == _tiles.keys():
		return
	for tile: PictureButton in _tiles.values():
		tile.queue_free()
	_tiles.clear()
	for building_id: String in ids:
		var data: Dictionary = _buildings[building_id]
		var tile := PictureButton.new(ItemSlot.icon_of(data), String(data.get("name", "?")), TILE, TILE_PICTURE)
		tile.mouse_entered.connect(_point_at.bind(building_id))
		tile.mouse_exited.connect(_point_at.bind(""))
		tile.pressed.connect(func() -> void: building_chosen.emit(building_id))
		_build_bar.add_child(tile)
		_tiles[building_id] = tile
	_point_at("")
	_refresh_build_bar()


## Preise in der Leiste und der Kasten darüber. Was fehlt, ist auf der Kachel nur orange, im Kasten steht es auch in Worten.
func _refresh_build_bar() -> void:
	if not _build_bar.visible or _village == null:
		return
	# Mehr als eine Reihe: alle gleich lang, sonst stünde die zwölfte Kachel allein.
	var gap: int = _build_bar.get_theme_constant("h_separation")
	var fit: int = int((get_viewport().get_visible_rect().size.x + gap) / (TILE.x + gap))
	var row: int = ceili(_tiles.size() / maxf(1.0, ceilf(_tiles.size() / float(fit))))
	_build_bar.custom_minimum_size.x = row * (TILE.x + gap) - gap
	var have: Callable = CostRow.stock_of(_village, _inventory)
	for building_id: String in _tiles:
		var full: String = BuildMode.limit_problem(building_id, _buildings[building_id], _village)
		_tiles[building_id].set_state(PictureButton.State.OPEN if full.is_empty() else PictureButton.State.LOCKED, false)
		_tiles[building_id].show_cost(_buildings[building_id].get("cost", {}), have)
		if not full.is_empty():
			_tiles[building_id].show_note(full.get_slice(" (", 0))  # „Kein Platz“; wie viele es sind und was hilft, steht im Kasten
	if not _pointed.is_empty():
		var cost: Dictionary = _buildings[_pointed].get("cost", {})
		var lacking: Dictionary = _village.missing(cost, _inventory)
		var full: String = BuildMode.limit_problem(_pointed, _buildings[_pointed], _village)
		_about_cost.show_cost(cost, have)
		_about_cost.visible = full.is_empty()
		($Bottom/About/Lines/Missing as Label).text = BuildMode.missing_text(lacking, _items) if full.is_empty() else full
		$Bottom/About/Lines/Missing.visible = not (full.is_empty() and lacking.is_empty())


## Eigener Kasten statt tooltip_text: Godots Hinweis-Kästchen verdeckt die Meldungen unten, und Esc schließt erst nur das Kästchen.
func _point_at(building_id: String) -> void:
	_pointed = building_id
	_about.visible = not building_id.is_empty()
	if _about.visible:
		($Bottom/About/Lines/Head/Name as Label).text = String(_buildings[building_id].get("name", "?"))
		($Bottom/About/Lines/Text as Label).text = Controls.fill(about_text(_buildings[building_id], _items, _village))
		_refresh_build_bar()


## Alle Gegenstände auf einmal, in der Reihenfolge von items.json: So behält jeder Rohstoff seine Stelle. Sichtbar ist nur, was da ist.
func _build_stock() -> void:
	for item_id: String in _items:
		var entry := HBoxContainer.new()
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE  # sonst wählt man darunter in der Karte nichts aus
		entry.add_theme_constant_override("separation", 3)
		var icon := TextureRect.new()
		icon.texture = ItemSlot.icon_of(_items[item_id])
		icon.custom_minimum_size = Vector2(STOCK_ICON, STOCK_ICON)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(icon)
		var count := Label.new()
		count.custom_minimum_size.x = STOCK_COUNT_WIDTH
		count.theme_type_variation = &"HudLabel"
		entry.add_child(count)
		_stock_counts[item_id] = count
		_stock.add_child(entry)


## Leute als Text, z. B. „Leute 4/9“; wer noch keinen Platz hat, steht dahinter: „Leute 4/4 (2 warten auf eine Hütte)“.
static func people_text(village: Village) -> String:
	var waiting: int = village.waiting_units()
	var text: String = GameData.say("Leute %d/%d") % [village.head_count(), village.unit_capacity()]
	if waiting == 0:
		return text
	if village.can_grow():
		return text + GameData.say(" (%d wartet auf eine Hütte)" if waiting == 1 else " (%d warten auf eine Hütte)") % waiting
	return text + GameData.say(" (%d wartet auf Platz)" if waiting == 1 else " (%d warten auf Platz)") % waiting


func _process(delta: float) -> void:
	if _hint_time_left > 0.0 and _hint.visibility_layer > 0:  # hinter einem Fenster wartet die Meldung, bis man sie lesen kann
		_hint_time_left -= delta
		_hint.visible = _hint_time_left > 0.0
		if not _hint.visible and not _standing_hint.is_empty():
			show_hint(_standing_hint, INF)
	if not hello.is_empty():
		_say_hello()
	if _abilities != null:
		_energy_bar.max_value = _abilities.max_energy
		_energy_bar.value = _abilities.energy
	var camera: Camera3D = get_viewport().get_camera_3d()
	var enemy: Building = null if _village == null or _village.enemies.is_empty() else _village.enemies[0].main_building
	if enemy == null and _village != null and not _village.enemies.is_empty() and not _village.enemies[0].buildings.is_empty():
		enemy = _village.enemies[0].buildings[0]  # kein Lager mehr, aber es steht noch etwas (Ziel „alle Gebäude“)
	_enemy_label.visible = camera != null and is_instance_valid(enemy)
	if camera == null:
		return
	var here: Vector3 = camera.get_parent_node_3d().global_position  # bei der Figur; in der Karte die Bildmitte
	if _enemy_label.visible:
		var beaten: bool = _village.enemies[0].leader == null and _village.counts.has("leader")  # ohne Lager und nach dem Sieg geht er von selbst
		_enemy_label.text = _village.enemies[0].name + ": " + direction_text(here, -camera.global_basis.z, enemy.global_position) + (GameData.say(" · Anführer besiegt") if beaten else "")
	var find: Building = null if finds == null else finds.nearest(here)
	_find_label.visible = find != null
	if find != null:
		_find_label.text = "%s: %s" % [find.data["name"], direction_text(here, -camera.global_basis.z, find.global_position)]
	_show_portals(here, -camera.global_basis.z)
	if _village != null and not _village.enemies.is_empty():
		_warn_of_raid(_village.enemies[0].raid, here, -camera.global_basis.z)


## Steht da, solange Angreifer unterwegs sind: wie viele noch leben und wo der nächste ist. Die Alarmglocke läutet nur,
## wenn die Warnung erscheint (auch nach dem Laden mitten in einem Angriff).
func _warn_of_raid(raid: Array[Node3D], from: Vector3, forward: Vector3) -> void:
	var raiders: Array[Node3D] = raid.filter(func(soldier: Variant) -> bool: return Combat.is_alive(soldier))
	if not raiders.is_empty():
		_raid_label.text = GameData.say("Angriff! %d %s, %s") % [raiders.size(), GameData.say("Soldat" if raiders.size() == 1 else "Soldaten"),
			direction_text(from, forward, Combat.nearest(raiders, from, INF).global_position)]
		if not _raid_label.visible:
			Sounds.ui("raid")
			Program.note(_raid_label.text)
	_raid_label.visible = not raiders.is_empty()


## Steht da, solange die Uhr eines Portals läuft; beim Gegner läutet dazu die Alarmglocke, auch nach dem Laden. Der Name des Volkes in Klammern
## passt in der Einzahl wie in der Mehrzahl.
func _show_portals(from: Vector3, forward: Vector3) -> void:
	var own: Portal = Portal.running(_village)
	var foe: Portal = null if _village == null or _village.enemies.is_empty() else Portal.running(_village.enemies[0])
	if foe != null and not _foe_portal_label.visible:
		Sounds.ui("raid")
	_show_clock(_portal_label, own, GameData.say("Portal: %s"), CLOCK_GROWS[0])
	_show_clock(_foe_portal_label, foe, "" if foe == null else GameData.say("Portal (%s): %s · %s") % [_village.enemies[0].name, "%s",
		direction_text(from, forward, foe.building.global_position)], CLOCK_GROWS[1])


## In den letzten Sekunden wird die Zeile größer, statt zu blinken.
func _show_clock(label: Label, portal: Portal, text: String, grows: int) -> void:
	label.visible = portal != null
	if portal == null:
		return
	label.text = text % Portal.clock(portal.left)
	var size: int = roundi(lerpf(CLOCK_SIZE, grows, Portal.close(portal.left)))
	if label.get_theme_font_size(&"font_size") != size:
		label.add_theme_font_size_override(&"font_size", size)


## Entfernung und Richtung relativ zur Blickrichtung, z. B. „152 Blöcke, rechts vorne“.
static func direction_text(from: Vector3, forward: Vector3, to: Vector3) -> String:
	const SIDES: Array[String] = ["vorne", "rechts vorne", "rechts", "rechts hinten", "hinten", "links hinten", "links", "links vorne"]
	var offset := Vector2(to.x - from.x, to.z - from.z)
	var angle: float = Vector2(forward.x, forward.z).angle_to(offset)
	var blocks: int = roundi(offset.length())
	return "%d %s, %s" % [blocks, GameData.say("Block" if blocks == 1 else "Blöcke"),
		GameData.say(SIDES[posmod(roundi(angle / (PI / 4.0)), 8)])]


func _refresh_village() -> void:
	var research: Research = _village.research
	_village_label.text = people_text(_village)
	if research != null:
		_age_label.text = research.age_name(research.age) + " ·"
		_village_label.text = "%d · %s" % [floori(research.points), _village_label.text]
	var kinds: int = 0
	for item_id: String in _stock_counts:
		var amount: int = _village.get_stock(item_id)
		_stock_counts[item_id].text = str(amount)
		(_stock_counts[item_id].get_parent() as Control).visible = amount > 0
		kinds += int(amount > 0)
	# Zwei Reihen. Reichten sie bis hinter den Kasten „Nächster Schritt“, werden es mehr.
	var room: float = get_viewport().get_visible_rect().size.x - GuideCard.MARGIN - GuideCard.AREA.x - WindowFrame.GAP - _stock.global_position.x
	_stock.columns = clampi(ceili(kinds / 2.0), STOCK_COLUMNS, int(room / STOCK_ENTRY))
	_refresh_build_bar()


## Munition der Waffe in der Hand, z. B. „Kugeln: 34“; "" ohne Schusswaffe.
static func ammo_text(inventory: Inventory, items: Dictionary) -> String:
	var ammo: String = String(Equipment.ranged_of(inventory.get_selected(), items).get("ammo", ""))
	return "" if ammo.is_empty() else "%s: %d" % [String(items.get(ammo, {}).get("name", ammo)), inventory.count(ammo)]


func _refresh() -> void:
	_ammo_label.text = ammo_text(_inventory, _items)
	_ammo_label.visible = not _ammo_label.text.is_empty()
	for i: int in _slots.size():
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
		_slots[i].set_highlighted(i == _inventory.selected)
	_refresh_build_bar()
