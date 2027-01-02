class_name Player
extends CharacterBody3D
## Spielfigur: laufen, springen, Mausblick, Wechsel 1st/3rd Person (Taste V).
## Verwaltet auch die Fenster (Inventar, Forschung, Schmiede …): immer nur eins offen, Esc schließt es.
## Ohne offenes Fenster öffnet Esc das Menü (PauseMenu), ebenso jeder Wechsel zu einem anderen Programm.
## Blick-Logik angelehnt an Zylann/voxelgame (MIT), siehe CREDITS.md.

signal menu_chosen(action: String)  ## aus dem Esc-Menü: "save", "difficulty", "menu" oder "quit", im Siegfenster auch "again" – die Welt führt es aus

const THIRD_PERSON_DISTANCE: float = 4.0
const SHOULDER_DISTANCE: float = 0.6  ## Kamera seitlich über der rechten Schulter, damit die Figur das Ziel nicht verdeckt
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.8
const STEP_LENGTH: float = 2.2  ## Blöcke je Schritt (für den Ton)
const LANDING: float = 4.6  ## so schnell (Blöcke je Sekunde) hört man den Aufprall: nach jedem Sprung, noch nicht nach einer Stufe hinunter
const HARD_LANDING: float = 9.0  ## … und so schnell ist es ein schwerer: ab etwa vier Blöcken Tiefe
const HELD_POSITION := Vector3(0.32, -0.28, -0.55)  ## Gegenstand in der Hand, unten rechts vor der Kamera …
const HELD_FOV: float = 80.0  ## … bei diesem Blickfeld (Grad), siehe _apply_options
const GRIPS: Dictionary[String, Array] = {  ## Art -> Ort des Gegenstands, Drehung (Grad), Faust daneben, wohin der Unterarm zeigt, Rollen (Grad)
	"empty": [Vector3.ZERO, Vector3.ZERO, Vector3(0.33, -0.05, -0.02), Vector3(-0.32, 0.48, -0.82), 10.0],  # rechts neben den Fähigkeiten, weiter links steckte sie hinter der Leiste
	"thing": [Vector3(0.0, 0.045, 0.0), Vector3.ZERO, Vector3(0.03, -0.08, 0.03), Vector3(-0.38, 0.42, -0.82), 10.0],
	"torch": [Vector3.ZERO, Vector3.ZERO, HeldItem.MODEL_PLACE, Vector3(-0.38, 0.42, -0.82), 10.0],
	"tool": [Vector3(0.09, -0.09, -0.10), Vector3(-25.0, 50.0, 0.0), Vector3(-0.013, 0.012, 0.021), Vector3(-0.42, 0.42, -0.80), 15.0],
	"bow": [Vector3(0.06, 0.0, -0.28), Vector3(-10.0, 55.0, -5.0), Vector3(0.10, 0.0, 0.09), Vector3(-0.22, 0.55, -0.80), 0.0],
	"gun": [Vector3(0.0, 0.0, -0.20), Vector3.ZERO, Vector3(0.0, -0.05, 0.17), Vector3(-0.25, 0.42, -0.87), 0.0]}
const SWORD_MOVE := Vector3(0.20, -0.035, -0.125)  ## ein Schwert ruht so viel weiter rechts unten …
const SWORD_TURN := Vector3(-31.0, -12.0, -26.0)  ## … und nach vorn und außen gekippt (Grad), sonst verdeckt die Klinge, was man ansieht
const SWING_MOVE := Vector3(-0.2, 0.07, -0.08)  ## ein Hieb bewegt die Hand so weit zum Fadenkreuz hin …
const SWING_TURN := Vector3(-60.0, 30.0, 0.0)  ## … und kippt sie dabei nach vorn (Grad)
const LEAP_SECONDS: float = 0.4  ## so lange trägt ein Ausweichsprung
const HOME_GAP: int = 3  ## so viele Blöcke vor dem Lager steht man nach einer Niederlage wieder auf: Man sieht es ganz
const SIGHT: float = 64.0  ## So weit muss man nach einer Niederlage sehen, bevor das Schwarz aufgeht: Bald dahinter beginnt der Dunst
const SWING_SECONDS: float = 0.3  ## hin und zurück; so oft klingt auch ein Block beim Abbauen ("gap" in sounds.json)

@export var speed: float = 5.0
@export var jump_velocity: float = 5.0
@export var mouse_sensitivity: float = 0.25  ## Grad pro Pixel Mausbewegung

var _look_factor := Vector2.ONE  ## Empfindlichkeit aus den Einstellungen; y negativ = hoch und runter umgekehrt
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _ground_loaded: bool = false
var _away: bool = false  ## ein anderes Programm ist vorne

@onready var _head: Node3D = $Head  ## mit Kamera; hängt nicht am Körper (top_level), siehe _place_head
@onready var _eye_height: float = _head.position.y
## Zwei Teleskopstangen: erst vom Kopf zur Schulter, dann nach hinten. Beide fahren bei Wänden ein,
## so landet die Kamera nie im Fels (auch nicht in engen Tunneln).
@onready var _shoulder_arm: SpringArm3D = $Head/ShoulderArm
@onready var _spring_arm: SpringArm3D = $Head/ShoulderArm/SpringArm3D
@onready var _camera: Camera3D = $Head/ShoulderArm/SpringArm3D/Camera3D
@onready var _hand_lens: Node3D = $Head/ShoulderArm/SpringArm3D/Camera3D/HandLens  ## darin die Hand der Ich-Sicht
@onready var _sway: Node3D = $Head/ShoulderArm/SpringArm3D/Camera3D/HandLens/Sway  ## … sie geht beim Laufen, Springen und Landen mit
@onready var _hurt: HurtEdge = $HurtEdge
@onready var _ears: AudioListener3D = $Head/Ears  ## hier hört man, auch wenn die Kamera hinter der Figur steht
@onready var _body: MeshInstance3D = $Body
@onready var _interaction: BlockInteraction = $BlockInteraction
@onready var _hud: Hud = $HUD
@onready var _build_mode: BuildMode = $BuildMode
@onready var _map_view: MapView = $MapView

var inventory: Inventory
var _items: Dictionary
var _blocks: Dictionary
var _enchantments: Dictionary
var village: Village
var hero := Hero.new()  ## Klasse der Figur; die Welt setzt sie vor setup(), ohne sie ändert sich nichts
var abilities := Abilities.new()
var finds: Finds  ## was es zu entdecken gibt (die Welt setzt es); null in der Welt von früher
var buffs := Buffs.new()  ## Wirkungen auf Zeit, z. B. aus einer Fähigkeit
var health: float = 1.0
var max_health: float = 1.0
var _base_health: float = 1.0  ## Leben, Erholung und Pause davor aus player.json, noch ohne Klasse
var _regen: float = 0.0  ## Leben pro Sekunde
var _regen_delay: float = 0.0  ## Sekunden ohne Treffer, bevor die Erholung beginnt
var untargetable: bool = false  ## kurz nach dem Tod: Gegner lassen von der Figur ab (Combat.is_alive), Treffer zählen nicht
var _protection: float = 0.0  ## so lange hält dieser Schutz (player.json "respawn_protection")
var _protected_left: float = 0.0
var _since_hit: float = 0.0
var _spawn_point: Vector3
var _order_reach: float = 60.0  ## so weit reicht der Angriffsbefehl (Taste G)
var _window: Control  ## gerade offenes Fenster, sonst null
var _window_action: String = ""  ## Taste, die dieses Fenster auch wieder schließt
var _goals: GoalsWindow  ## Seite „Ziele“
var _used_building: Building  ## Gebäude, zu dem das offene Fenster gehört (wird es zerstört, geht das Fenster zu)
var _uses_building: bool = false  ## eigener Merker: ein zerstörtes Gebäude sieht für Godot aus wie "keins"
var _figure: Figure  ## Modell aus player.json "model"; null = schlichte Kapsel
var _hand: Node3D  ## Hand in der Ich-Sicht, darin _held; sie schwingt beim Abbauen und Schlagen
var _swing: Tween
var _arm: MeshInstance3D  ## der rechte Arm der Figur; null = Klasse ohne Modell
var _fist: Vector3  ## so weit neben _hand liegt die Faust
var _rest := Transform3D(Basis.IDENTITY, HELD_POSITION)  ## die Hand in Ruhe, hier beginnt und endet jeder Hieb
var _foot: float = 1.0  ## welcher Fuß gerade vorn ist, 1 oder -1
var _dip: float = 0.0  ## so tief drückt die Landung die Hand noch hinunter
var _held: Node3D  ## der gewählte Gegenstand in der Ich-Sicht: Modell von Waffe oder Werkzeug, sonst HeldItem; null = leere Hand
var _held_id: String = "?"  ## "?" = noch nie gewählt
var _muzzle: Vector3  ## Mündung von _held, wenn es eine Schusswaffe ist
var _leap: Vector3  ## Tempo des Ausweichsprungs …
var _leap_left: float = 0.0  ## … und wie lange er noch trägt
var _walked: float = 0.0  ## Weg seit dem letzten Schritt


## Wird von der Welt aufgerufen, sobald Blöcke und Daten geladen sind.
func setup(terrain: VoxelTerrain, library: VoxelBlockyLibrary, blocks: Dictionary, items: Dictionary,
		player_data: Dictionary, own_village: Village, buildings: Dictionary, buildings_root: Node3D,
		world: WorldAccess, map_camera: Dictionary, enchantments: Dictionary = {}) -> void:
	_items = items
	_enchantments = enchantments
	_blocks = blocks
	village = own_village
	collision_mask = Building.mask_of(village)
	_base_health = float(player_data.get("health", 100.0))
	_regen = float(player_data.get("health_regen", 1.0))
	_regen_delay = float(player_data.get("health_regen_delay", 8.0))
	_protection = float(player_data.get("respawn_protection", 8.0))
	_spawn_point = global_position
	_figure = Figure.create(String(hero.info("model", player_data.get("model", ""))), BODY_HEIGHT,
		Color.html(String(player_data.get("cloth", "#ffffff"))))
	if _figure != null:
		_body.mesh = null  # der Knoten bleibt: er schaltet die Figur in der Ich-Sicht aus
		_figure.position.y = -_body.position.y
		_body.add_child(_figure)
	_order_reach = float(player_data.get("order_reach", 60.0))
	inventory = Inventory.new(items, int(player_data.get("hotbar_slots", 9)), int(player_data.get("inventory_slots", 18)))
	_interaction.reach = float(player_data.get("reach", 10.0))
	_interaction.attack_damage = float(player_data.get("damage", 2.0))
	_interaction.attack_cooldown = float(player_data.get("attack_cooldown", 0.6))
	_interaction.attack_reach = float(player_data.get("attack_reach", 3.0))
	_interaction.attack_min_strength = float(player_data.get("attack_min_strength", 0.1))
	_interaction.no_harvest_speed = float(player_data.get("no_harvest_speed", 0.3))
	_interaction.world = world
	_interaction.setup(terrain, library, blocks, items, inventory, float(player_data.get("mining_speed", 1.0)), village)
	_hud.setup(inventory, items, buildings, enchantments)
	_hud.building_chosen.connect(func(id: String) -> void: _build_mode.set_active(true, id))
	_interaction.mining_progress_changed.connect(_hud.set_mining_progress)
	_interaction.attack_charge_changed.connect(_hud.set_attack_charge)
	_interaction.hint.connect(_hud.show_hint)
	_hud.train_window.demolished.connect(func(text: String) -> void:
		_set_window(null)
		_hud.show_hint(text, 4.0))
	_hud.train_window.switched_on.connect(_set_window.bind(null))
	_build_mode.setup(village, buildings, items, inventory, buildings_root, world)
	_build_mode.hint.connect(_hud.show_hint)
	_hud.show_village(village)
	abilities.setup(self)
	_hud.show_hero(self)
	for page: ResearchTree in [_hud.research_tree, _hud.magic_tree, _hud.class_tree]:
		page.show_tabs(not hero.class_id.is_empty())
		page.page_chosen.connect(_show_page)
	_hud.research_tree.advanced.connect(func() -> void:
		if _window == _hud.research_tree:  # endet das Spiel mit dem Aufstieg, steht schon „Gewonnen!“ da
			_set_window(null)
			_hud.show_age(village.research.age_data(village.research.age)))
	_hud.research_tree.demo_ended.connect(_show_demo_end)
	_goals = GoalsWindow.new()
	_hud.add_child(_goals)
	_goals.setup(village, GameData.load_game(GameData.MILESTONES_PATH), not hero.class_id.is_empty())
	_goals.page_chosen.connect(_show_page)
	_hud.pause_menu.chosen.connect(func(action: String) -> void:
		if action != "difficulty":
			_set_window(null)
		if action != "resume":
			menu_chosen.emit(action))
	_hud.end_window.menu_requested.connect(menu_chosen.emit)
	_hud.end_window.resumed.connect(_close_window)
	_map_view.setup(world, village, map_camera)
	_map_view.hint.connect(_hud.show_hint)
	_map_view.building_clicked.connect(_use_building)
	_interaction.usable_building_changed.connect(func(building: Building) -> void:
		_hud.show_interact_hint("" if building == null else GameData.say("{interact}: %s benutzen") % String(building.data.get("name", "?"))))
	inventory.changed.connect(_update_held, CONNECT_DEFERRED)  # zweimal Mausrad im selben Bild: Das Werkzeug dazwischen entsteht gar nicht erst
	_update_held()
	hero.changed.connect(_update_max_health)
	_update_max_health()
	health = max_health
	_hud.set_health(health, max_health)


## Höchstes Leben nach der Klasse. Ein Zuwachs kommt gleich zum Leben dazu; sinkt es (Umlernen), wird nur gekappt.
func _update_max_health() -> void:
	var before: float = max_health
	max_health = stat("max_health", _base_health)
	health = minf(health + maxf(0.0, max_health - before), max_health)
	_hud.set_health(health, max_health)


## Für den Spielstand: Ort, Blick, Leben, Klasse, Ansicht und Inventar.
func save_state() -> Dictionary:
	return {"position": global_position, "yaw": rotation.y, "pitch": _head.rotation.x, "health": health, "hero": hero.save_state(),
		"third_person": _spring_arm.spring_length > 0.0, "inventory": inventory.save_state()}


## Nach setup(): stellt die Figur an ihren gespeicherten Ort. Sie fällt erst, wenn das Gelände dort trägt.
func load_state(state: Dictionary) -> void:
	rotation.y = float(state.get("yaw", 0.0))
	_head.rotation.x = float(state.get("pitch", 0.0))
	_ground_loaded = false
	hero.load_state(state.get("hero", {}))
	inventory.load_state(state.get("inventory", {}))
	health = clampf(float(state.get("health", max_health)), 1.0, max_health)  # erst jetzt steht das höchste Leben fest
	_hud.set_health(health, max_health)
	abilities.refill()
	_set_third_person(bool(state.get("third_person", false)))
	_put_at(state.get("position", global_position))


func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	_hud.set_health(health, max_health)


## Farbiger Schein, wenn eine Fähigkeit die Figur trifft (in der Ich-Sicht nicht zu sehen).
func glow(color: Color, seconds: float) -> void:
	if _figure != null:
		_figure.glow(color, seconds)


## Treffer: die getragene Rüstung zieht ab. Bei 0 Leben geht es am Hauptlager weiter (siehe _die).
func take_damage(amount: float, attacker: Node3D = null, strength: float = 1.0) -> void:
	if untargetable:
		return
	health -= Combat.damage_after_armor(amount, stat("armor", 0.0), strength)
	_since_hit = 0.0
	Sounds.battle(global_position)
	Sounds.ui("player_died" if health <= 0.0 else "player_hurt")
	if health <= 0.0:
		_die(attacker)
	else:
		Sounds.ui("player_pain")
		Effects.hit(_figure, attacker)
		_hurt.strike()
	_hud.set_health(health, max_health)


## Besiegt: Die Figur steht mit vollem Leben wieder vor dem Hauptlager und sieht es an. Ist ringsum kein Platz, steht sie auf seinem Dach, ohne Lager
## am Startpunkt.
## Rohstoffe im Inventar sind weg; Werkzeug, Waffe und Rüstung bleiben.
func _die(attacker: Node3D) -> void:
	_interaction.lock_until_release()  # sonst überschreibt „Keine Munition“ gleich die Meldung unten
	inventory.drop_resources()
	if _window != _hud.end_window:  # "Gewonnen"/"Verloren" bleibt stehen, sonst wäre der Knopf zum Startbildschirm weg
		_set_window(null)
	_build_mode.set_active(false)  # auch sein Hinweis stünde sonst gleich über der Meldung unten
	health = max_health
	velocity = Vector3.ZERO
	_leap_left = 0.0
	_ground_loaded = false  # am neuen Ort erst fallen, wenn das Gelände dort geladen ist
	untargetable = true  # sonst würden die Angreifer sie am Lager gleich wieder besiegen
	_protected_left = _protection
	var home: Building = village.main_building
	var place: Vector3 = _spawn_point
	if home != null:
		var middle: Vector3 = Vector3(home.origin) + Vector3(home.size.x, 0.0, home.size.z) / 2.0
		var front: Vector3 = middle + home.global_basis.z * (HOME_GAP + 2.0)
		var spots: Array[Vector3] = home.free_spots(_interaction.world, HOME_GAP)
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(front) < b.distance_squared_to(front))
		place = middle + Vector3.UP * (home.size.y + 0.1) if spots.is_empty() else spots[0]
		rotation.y = atan2(place.x - middle.x, place.z - middle.z)
		_head.rotation.x = 0.0
	_put_at(place)
	_hurt.darken()
	_hud.show_hint("Der Anführer des Gegners hat dich besiegt. Rohstoffe verloren – komm mit Soldaten wieder!"
		if attacker is Villager and attacker == (attacker as Villager).village.leader
		else "Du wurdest besiegt – die Rohstoffe aus dem Inventar sind verloren", 6.0)


## Leben nach delta Sekunden: erholt sich erst, wenn delay Sekunden kein Treffer kam.
static func regenerated(current: float, maximum: float, since_hit: float, delay: float, rate: float, delta: float) -> float:
	return current if since_hit < delay else minf(maximum, current + rate * delta)


## Wert der Figur (z. B. "mining_speed"): Grundwert, dann getragene Ausrüstung, Forschung des Dorfes, Klasse und zuletzt
## die Wirkungen auf Zeit.
## with_held = false: ohne das Stück in der Hand (siehe Equipment.worn_effects).
func stat(stat_name: String, base: float, with_held: bool = true) -> float:
	return buffs.apply(stat_name, hero.stat(stat_name, Equipment.player_stat(stat_name, base, village, inventory, _items, _enchantments, with_held)))


func is_building() -> bool:
	return _build_mode.active


func is_map_view() -> bool:
	return _map_view.active


## Sieht der Spieler durch das Fadenkreuz, ohne Fenster davor und ohne zu bauen? Nur dann gilt, worauf er zeigt.
func is_aiming() -> bool:
	return _window == null and not is_building() and not is_map_view()


func _ready() -> void:
	_shoulder_arm.add_excluded_object(get_rid())
	_spring_arm.add_excluded_object(get_rid())
	_place_head(global_position)
	_set_third_person(false)
	_apply_options(GameData.load_game(GameData.SETTINGS_PATH))
	Options.start(get_tree()).changed.connect(_apply_options)


## Maus und Blickfeld nach den Einstellungen: beim Start und sobald der Spieler etwas umstellt.
func _apply_options(settings: Dictionary) -> void:
	_look_factor = Vector2(1.0, -1.0 if settings["mouse"]["invert"] else 1.0) * float(settings["mouse"]["sensitivity"])
	_camera.fov = settings["display"]["fov"]
	# So weit gestreckt, wie das Blickfeld enger ist: Der Gegenstand in der Hand steht im Bild immer gleich groß an derselben Stelle.
	_hand_lens.scale.z = tan(deg_to_rad(HELD_FOV / 2.0)) / tan(deg_to_rad(_camera.fov / 2.0))


## Ein anderes Programm ist vorne (Alt+Tab): Das Spiel wartet im Esc-Menü. Beim Laden erst, sobald die Figur am Boden steht. Hinter
## „Gewonnen!“ und in der Leistungs-Probe bleibt alles, wie es ist.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _ground_loaded and not get_tree().paused and _window != _hud.end_window \
			and not OS.get_cmdline_user_args().has(Benchmark.SWITCH):
		_set_window(_hud.pause_menu, "release_mouse")


## screen_relative statt relative: Die Oberfläche wächst mit dem Bildschirm, die Drehung für denselben Mausweg nicht.
func _look(event: InputEventMouseMotion) -> void:
	var motion: Vector2 = event.screen_relative * mouse_sensitivity * _look_factor
	rotate_y(deg_to_rad(-motion.x))
	_head.rotation.x = clampf(_head.rotation.x - deg_to_rad(motion.y), deg_to_rad(-89.0), deg_to_rad(89.0))
	_place_head()  # ein Klick im selben Bild zielt schon dorthin


## Fenster fangen jeden Klick ab. Liegt ihre Taste auf der Maus, schließt der Klick sie darum schon hier.
## Links bedient jedes Fenster, rechts Inventar und Lager: Dort bleibt nur Esc.
func _input(event: InputEvent) -> void:
	if _window == null or not event.is_action_pressed(_window_action):
		return
	var button: int = Controls.code_in(event)
	if button in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] \
			or (button == MOUSE_BUTTON_RIGHT and _window not in [_hud.inventory_window, _hud.stock_window]):
		_close_window()


## Der Spieler schließt das offene Fenster selbst: hörbar, anders als wenn es von allein zugeht.
func _close_window() -> void:
	Sounds.ui("bag_close" if _window == _hud.inventory_window else "book_close")
	_set_window(null)
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if inventory != null and _window != null:
		# Ein Fenster ist offen: Esc oder seine eigene Taste schließt es, alles andere (Tab, I, R, Bauen …) ist gesperrt.
		if event.is_action_pressed("release_mouse") or event.is_action_pressed(_window_action):
			_close_window()
		elif _window is ResearchTree or _window is GoalsWindow:  # dort springen R, M und K auf ihre Seite
			_open_page_of(event)
		return
	if inventory != null and event.is_action_pressed("map_view"):
		_set_map_view(not _map_view.active)
		Sounds.ui("map_open" if _map_view.active else "map_close")
		get_viewport().set_input_as_handled()
		return
	if _build_mode.active and event.is_action_pressed("release_mouse"):
		_build_mode.set_active(false)  # Esc bricht das Bauen ab, in beiden Ansichten
		Sounds.ui("book_close")
		get_viewport().set_input_as_handled()
		return
	if inventory != null and event.is_action_pressed("release_mouse"):
		_set_window(_hud.pause_menu, "release_mouse")  # Esc ohne offenes Fenster: Menü, in beiden Ansichten
		get_viewport().set_input_as_handled()
		return
	if inventory != null and _open_page_of(event):  # in beiden Ansichten
		return
	if _map_view.active:
		return  # in der Kartenansicht steuert MapView; kein Umschauen, keine Schnellleiste, Klick fängt die Maus nicht ein
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		_look(event as InputEventMouseMotion)
	elif captured and inventory != null and _handle_hotbar_input(event):
		Sounds.ui("hotbar")
		get_viewport().set_input_as_handled()
	elif captured and inventory != null and _handle_ability_input(event):
		get_viewport().set_input_as_handled()
	elif inventory != null and event.is_action_pressed("inventory"):
		_set_window(_hud.inventory_window, "inventory")
		get_viewport().set_input_as_handled()
	elif captured and inventory != null and event.is_action_pressed("interact"):
		if _interaction.usable_building != null:
			_use_building(_interaction.usable_building)
		elif finds == null or not finds.open_chest():
			Sounds.ui("denied")
		get_viewport().set_input_as_handled()
	elif captured and inventory != null and event.is_action_pressed("build"):
		_build_mode.set_active(not _build_mode.active)
		Sounds.ui("book_open" if _build_mode.active else "book_close")
		get_viewport().set_input_as_handled()
	elif captured and event.is_action_pressed("follow"):
		_hud.show_hint(_map_view.toggle_follow(self))
	elif captured and event.is_action_pressed("attack_target"):
		var foe: Node3D = _interaction.pointed_foe(_order_reach)
		if foe == null:
			Sounds.ui("denied")
		_hud.show_hint("Kein Gegner im Fadenkreuz" if foe == null else _map_view.order_attack(foe))
	elif captured and event.is_action_pressed("release_units"):
		_hud.show_hint(_map_view.release())
	elif event.is_action_pressed("toggle_view"):
		_set_third_person(_spring_arm.spring_length == 0.0)
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not captured and (event.is_action_pressed("mine") or event.is_action_pressed("place")):
		# Klick ins Fenster holt die Maus zurück, ohne gleich einen Block abzubauen.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_place_head()
	_sway_hand(delta)


## Gerechnet wird 60-mal je Sekunde, gezeichnet auf schnellen Bildschirmen öfter: Der Körper gleitet dazwischen (physics_interpolation),
## der Kopf mit der Kamera auch. Nur der Blick wartet nicht, er folgt der Maus sofort.
func _place_head(body: Vector3 = get_global_transform_interpolated().origin) -> void:
	_head.global_position = body + Vector3.UP * _eye_height
	_head.rotation.y = rotation.y
	if _spring_arm.spring_length > 0.0 and _interaction.world != null:  # der See hält die Kamera auf wie fester Boden: Von unten ist er unsichtbar
		_spring_arm.spring_length = minf(THIRD_PERSON_DISTANCE, _interaction.world.way_to_water(_spring_arm.global_position, _spring_arm.global_basis.z))


## An einen anderen Ort stellen, ohne dass man die Figur dorthin gleiten sieht.
func _put_at(place: Vector3) -> void:
	global_position = place
	_place_head(place)  # schon das erste Bild zeigt den neuen Ort
	for arm: SpringArm3D in [_shoulder_arm, _spring_arm]:
		arm.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)  # sofort messen, sonst steht die Kamera der Außensicht ein Bild lang im Kopf
	reset_physics_interpolation()
	_dip = 0.0
	_sway.transform = Transform3D.IDENTITY


func _physics_process(delta: float) -> void:
	if not _is_terrain_ready():
		return  # nicht fallen, bevor das Gelände (mit Kollision) geladen ist, auch nicht beim Loslaufen in frisches Gelände
	if not _ground_loaded:  # gerade erst hierher gestellt: Start, Laden oder Niederlage
		_ground_loaded = _is_ground_below() and _hurt.may_wake(delta, _is_land_drawn())
		while _is_in_block():  # z. B. im Laub über dem Lagerdach: von selbst käme sie dort nie mehr heraus
			_put_at(global_position + Vector3.UP)
		if _ground_loaded and (_away or not DisplayServer.window_is_focused()):  # der Wechsel kam vielleicht, bevor es die Figur gab
			notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		elif _ground_loaded and _window == null:
			_set_window(null)  # fängt die Maus, nicht früher: Beim Laden gehört sie vielleicht einem anderen Programm
		if _ground_loaded:
			_hurt.wake()
		return
	if _uses_building and not Combat.is_alive(_used_building):
		_set_window(null)  # was geschehen ist, meldet die Welt
	buffs.tick(delta)
	abilities.tick(delta)
	_since_hit += delta
	_protected_left = _protection if _window == _hud.end_window else _protected_left - delta  # hinter „Gewonnen!“ kann sie sich nicht wehren
	untargetable = _protected_left > 0.0
	if health < max_health:
		health = regenerated(health, max_health, _since_hit, stat("health_regen_delay", _regen_delay), stat("health_regen", _regen), delta)
		_hud.set_health(health, max_health)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_pressed("jump") and not _map_view.active:
		velocity.y = stat("jump", jump_velocity)
		Sounds.ui("jump")

	var direction: Vector3 = _walk_direction()
	var move_speed: float = stat("move_speed", speed) * (1.0 if _interaction.world == null else _interaction.world.wading(global_position))
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if _leap_left > 0.0:
		_leap_left -= delta
		velocity.x = _leap.x
		velocity.z = _leap.z
	if _figure != null:
		var busy: bool = Input.is_action_pressed("mine") and not _map_view.active and _window == null
		_figure.play(Figure.animation_for(direction != Vector3.ZERO, busy, busy and _figure.is_armed(), _figure.is_armed(),
			_figure.lift(is_on_floor(), velocity.y)))
	var before: Vector3 = global_position
	var fall: float = 0.0 if is_on_floor() else -velocity.y
	move_and_slide()
	_place_head(global_position)  # gleich danach messen die Federarme der Außensicht, wie weit die Kamera zurück darf
	_walked += Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if is_on_floor() and (_walked >= STEP_LENGTH or fall > LANDING):
		_walked = 0.0
		_foot = -_foot
		_step_sound()
		if fall > LANDING:
			Sounds.ui("land_hard" if fall > HARD_LANDING else "land")
			_dip = 0.24 if fall > HARD_LANDING else 0.14


## Wohin die Tasten W A S D die Figur gerade schicken; ZERO = sie steht.
func _walk_direction() -> Vector3:
	if _map_view.active:  # in der Kartenansicht verschieben sie die Kamera, die Figur bleibt stehen
		return Vector3.ZERO
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()


## Schneller Satz über distance Blöcke in Laufrichtung, im Stehen nach hinten; so hoch wie ein Sprung, also auch über eine Stufe.
func leap(distance: float) -> void:
	var direction: Vector3 = _walk_direction()
	_leap = (transform.basis.z if direction == Vector3.ZERO else direction) * distance / LEAP_SECONDS
	_leap_left = LEAP_SECONDS
	velocity.y = stat("jump", jump_velocity)


## Schritt auf dem Block unter den Füßen (an einer Kante der daneben, auf dem die Figur noch steht); auf einem Gebäude liegt dort keiner, das klingt nach Holz.
## Im See platscht es.
func _step_sound() -> void:
	var world: WorldAccess = _interaction.world
	var id: String = "step_water" if world != null and world.is_water(Vector3i((global_position + Vector3.UP * 0.1).floor())) else ""
	for x: float in [0.0, -0.3, 0.3]:
		for z: float in [0.0, -0.3, 0.3]:
			if world != null and id.is_empty():
				id = Sounds.of_block("step", world.blocks.get(world.block_at(Vector3i((global_position + Vector3(x, -0.1, z)).floor())), {}))
	Sounds.ui("step_wood" if id.is_empty() else id)


## Schnellleiste: Mausrad und Tasten 1–9. Gibt true zurück, wenn die Eingabe dazu gehörte.
func _handle_hotbar_input(event: InputEvent) -> bool:
	if event.is_action_pressed("hotbar_next"):
		inventory.select(inventory.selected + 1)
		return true
	if event.is_action_pressed("hotbar_prev"):
		inventory.select(inventory.selected - 1)
		return true
	for i: int in inventory.hotbar_size:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			inventory.select(i)
			return true
	return false


## Fähigkeiten (Tasten Q, C und T). Gibt true zurück, wenn die Eingabe dazu gehörte.
func _handle_ability_input(event: InputEvent) -> bool:
	for i: int in Hero.ABILITY_SLOTS:
		if event.is_action_pressed("ability_%d" % (i + 1)):
			var problem: String = abilities.use(i + 1) if _ground_loaded and not is_building() else ""
			if not problem.is_empty() or is_building():
				Sounds.ui("denied")
			if not problem.is_empty():  # im Bau-Modus bleibt der Hinweis zum Bauen stehen
				_hud.show_hint(problem)
			return true
	return false


func _set_map_view(open: bool) -> void:
	_build_mode.set_active(false)
	_hud.set_map_mode(open)
	_map_view.set_active(open)  # nach der Anzeige: Lädt das Gelände noch, ersetzt dieser Hinweis den zur Bedienung
	if not _map_view.active:
		_ears.make_current()
	_body.visible = open or _spring_arm.spring_length > 0.0  # in der Karte sieht man die eigene Figur
	_hurt.visible = not _map_view.active
	_update_held()


## Öffnet ein Fenster (null = schließen). Bei offenem Fenster ist die Maus frei, damit sind Umschauen, Abbauen
## und Platzieren aus; beim Schließen wird sie nur in der Figur-Ansicht wieder eingefangen.
## close_action: die Taste, die dieses Fenster auch wieder schließt (z. B. "inventory" für I).
func _set_window(window: Control, close_action: String = "") -> void:
	_uses_building = false
	if _window != null:
		_window.call("close")  # alle Fenster haben open() und close()
	_window = window
	_window_action = close_action
	if window != null:
		Program.note("Fenster: %s (%s)" % [window.get_script().get_global_name(), close_action])
		_build_mode.set_active(false)
		if not _away and window != _hud.end_window:  # „Gewonnen!“ hat seine Melodie, und hinter einem anderen Programm bleibt es still
			Sounds.ui("bag_open" if window == _hud.inventory_window else "book_open")
		window.call("open")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not _map_view.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Die Tasten für Forschung, Magie und Klasse öffnen ihre Seite. Gibt true zurück, wenn die Eingabe dazu gehörte.
func _open_page_of(event: InputEvent) -> bool:
	for id: String in ["research", "magic", "class_tree"]:
		if event.is_action_pressed(id) and (id != "class_tree" or not hero.class_id.is_empty()):
			_show_page(id)
			get_viewport().set_input_as_handled()
			return true
	return false


## Eine Seite im Fenster der Forschung: Ihre eigene Taste schließt sie auch wieder. „Ziele“ hat keine, dort bleibt Esc.
func _show_page(id: String) -> void:
	if id == "goals":
		_set_window(_goals, "release_mouse")
	else:
		_set_window({"research": _hud.research_tree, "magic": _hud.magic_tree, "class_tree": _hud.class_tree}[id], id)


## Kurze Meldung unten, z. B. das Ziel des Spielmodus beim Start.
func show_message(text: String, seconds: float, sound: String = "") -> void:
	_hud.show_hint(text, seconds, null, sound)


## Spielende anzeigen (siehe EndWindow.show_result). Esc schließt das Fenster wieder.
func show_end(result: String, text: String, rows: Array, note: String, again: Array) -> void:
	Sounds.ui(result)
	_hud.end_window.show_result(result, text, rows, note, again)
	_set_window(_hud.end_window, "release_mouse")


## Ende der Probefassung: Statt des Aufstiegs steht da, was im vollen Spiel noch kommt. Bezahlt ist nichts, mit Esc geht es hier weiter,
## so lange steht das Spiel (EndWindow).
func _show_demo_end() -> void:
	Sounds.ui("new_age")
	_hud.end_window.show_demo_end(village.research)
	_set_window(_hud.end_window, "release_mouse")


## E auf ein fertiges Gebäude: öffnet das Fenster nach "opens" in buildings.json. In der Karte öffnet ein Klick für jedes dasselbe,
## auch für Baustellen: Die Figur steht vielleicht weit weg, was ihre Hände braucht, geht von dort nicht.
func _use_building(building: Building) -> void:
	match "training" if _map_view.active else String(building.data.get("opens", "")):
		"crafting":
			_hud.inventory_window.show_station(building.building_id)  # dasselbe Fenster mit dem großen Raster
			_set_window(_hud.inventory_window, "interact")
		"convert":
			_hud.convert_window.show_building(building)
			_set_window(_hud.convert_window, "interact")
		"enchanting":
			_set_window(_hud.enchant_window, "interact")
		"stock":
			_set_window(_hud.stock_window, "interact")
		"training", "portal":
			_hud.train_window.show_building(building, _map_view.active)
			_set_window(_hud.train_window, "map_view" if _map_view.active else "interact")
	_used_building = building
	_uses_building = _window != null


## Gewählter Gegenstand in der Hand: Werkzeug und Waffen als Modell ("model" bei "equipment"), alles andere als HeldItem, das man nur in der
## Ich-Sicht sieht.
func _update_held() -> void:
	if _hand == null:
		_hand = Node3D.new()  # gleitet nicht (HandLens): Ihr Schwung läuft schon in jedem Bild
		_hand.position = HELD_POSITION
		_sway.add_child(_hand)
		_arm = null if _figure == null else _figure.copy_hand()
		if _arm != null:
			_sway.add_child(_arm)
	var id: String = String(inventory.get_selected().get("item", ""))
	var item: Dictionary = _items.get(id, {})
	var equipment: Dictionary = item.get("equipment", {})
	var model: String = String(equipment.get("model", ""))
	var gun: bool = equipment.has("ranged")
	if _figure != null:
		_figure.hold(model, gun)
	if id != _held_id:
		_held_id = id
		if _held != null:
			_held.queue_free()
		_held = null if item.is_empty() else Models.weapon(model)
		var kind: String = "empty" if item.is_empty() else "thing"
		if _held != null:
			var barrel: bool = gun and equipment["ranged"].has("flash")  # mit Lauf, also kein Bogen; die Armbrust hat "flash": 0
			Models.show_in_front(_held)
			kind = "gun" if barrel else "bow" if gun else "tool"
			_held.rotation_degrees = GRIPS[kind][1]
			if barrel:
				_muzzle = Models.muzzle_of(_held)
		elif not item.is_empty():
			_held = HeldItem.create(item, _blocks)
			if not _held is MeshInstance3D:
				kind = "torch"
		if _held != null:
			_held.position += GRIPS[kind][0]
			_hand.add_child(_held)
		_fist = GRIPS[kind][0] + GRIPS[kind][2]
		_rest = Transform3D(Basis.IDENTITY, HELD_POSITION)
		if kind == "tool" and equipment["slot"] == "weapon":
			_rest = Transform3D(Basis.from_euler(SWORD_TURN * PI / 180.0), HELD_POSITION + SWORD_MOVE)
		if _swing == null or not _swing.is_running():
			_hand.transform = _rest
		if _arm != null:
			_arm.basis = Figure.arm_basis(GRIPS[kind][3], GRIPS[kind][4])
		_place_arm()
		for part: MeshInstance3D in _sway.find_children("*", "MeshInstance3D", true, false):
			part.layers = Daylight.HAND_LAYER
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # die Figur selbst wirft hier keinen: Eine Spitzhacke allein sähe am Boden aus wie ein Fleck
	_sway.visible = _spring_arm.spring_length == 0.0 and not _map_view.active


## Der Arm folgt der Faust, dreht sich beim Hieb aber nicht mit: Sonst sähe man sein Ende an der Schulter.
func _place_arm() -> void:
	if _arm != null:
		_arm.position = _hand.transform * _fist - _arm.basis * Figure.FIST


## Die Hand geht mit: beim Gehen wippt sie im Takt der Schritte, in der Luft bleibt sie zurück, beim Landen federt sie. Die Kamera bleibt ruhig.
func _sway_hand(delta: float) -> void:
	var aim := Vector3.ZERO
	if not is_on_floor():
		aim.y = clampf(velocity.y * -0.008, -0.04, 0.05)  # höher käme die Schulterplatte des Kriegers ins Bild
	elif Vector2(velocity.x, velocity.z).length() > 0.5:
		var step: float = _walked / STEP_LENGTH  # 0 = der Fuß setzt auf, genau dann klingt der Schritt
		aim = Vector3(sin(PI * step) * 0.012 * _foot, cos(PI * step) ** 2.0 * -0.022, 0.0)
	_dip = move_toward(_dip, 0.0, delta * 0.8)
	aim.y -= _dip
	var part: float = 1.0 - exp(-12.0 * delta)
	_sway.position = _sway.position.lerp(aim, part)
	_sway.rotation.x = lerpf(_sway.rotation.x, 0.0, part)


## Ein Hieb mit der Hand, in der Ich-Sicht schnell nach vorn, langsamer zurück, von außen mit dem Arm der Figur. Solange einer läuft, beginnt
## kein neuer.
func swing() -> void:
	if _swing != null and _swing.is_running():
		return
	_swing = create_tween()
	_swing.tween_method(_swing_to, 0.0, 1.0, SWING_SECONDS / 3.0)
	_swing.tween_method(_swing_to, 1.0, 0.0, SWING_SECONDS * 2.0 / 3.0)
	if _figure != null:
		_figure.swing()


## Der Hieb von 0 (Ruhe) bis 1 (ganz vorn).
func _swing_to(part: float) -> void:
	_hand.transform = _swung(part)
	_place_arm()


func _swung(part: float) -> Transform3D:
	return _rest.interpolate_with(
		Transform3D(Basis.from_euler(SWING_TURN * PI / 180.0), HELD_POSITION + SWING_MOVE), part)


## Der Hieb mit Werkzeug oder Waffe trifft jemanden: Die Klinge zieht einen hellen Bogen nach, in der Ich-Sicht oder an der Figur.
func slash() -> void:
	var way: Array[Transform3D] = []
	for i: int in 9:
		way.append((_swung(1.0) * _held.transform).affine_inverse() * _swung(1.0 - i / 8.0) * _held.transform)
	SwingArc.trail(_held, way, true)
	if _figure != null:
		_figure.slash()


## Ein Schuss: Die Hand ruckt zurück, und Schusswaffen (size über 0, der Bogen nicht) zeigen Mündungsfeuer, in der Ich-Sicht oder an der Figur.
func flash(size: float) -> void:
	MuzzleFlash.fire(_held, _muzzle, size, true)
	_sway.position.z += 0.05
	_sway.rotation.x += deg_to_rad(4.0)
	if _figure != null:
		_figure.flash(size)


## Der Platz, den die Figur einnimmt (für „kein Block in der Figur").
func get_body_aabb() -> AABB:
	return AABB(global_position - Vector3(BODY_RADIUS, 0.0, BODY_RADIUS),
		Vector3(BODY_RADIUS * 2.0, BODY_HEIGHT, BODY_RADIUS * 2.0))


func _set_third_person(enabled: bool) -> void:
	_spring_arm.spring_length = THIRD_PERSON_DISTANCE if enabled else 0.0
	_shoulder_arm.spring_length = SHOULDER_DISTANCE if enabled else 0.0
	_body.visible = enabled
	if inventory != null:
		_update_held()


func _is_ground_below() -> bool:
	# Der Strahl beginnt über den Füßen: steht die Figur schon genau auf dem Boden (nach dem Laden), träfe er sonst nichts.
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 500.0)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Trägt das Gelände rund um die Figur schon?
func _is_terrain_ready() -> bool:
	return _interaction.world == null or _interaction.world.has_collision(Vector3i(global_position.floor()))


## Ist rund um die Figur Land zu sehen? Bei einem Dorf sagt das Gelände immer ja: Dort hält der Anker den Boden bereit, ungezeichnet. Darum darf
## beim Zeichnen auch kein Stau sein. Ein paar Bodenstücke sind im Alltag immer in Arbeit (jemand gräbt), und was noch lädt, liegt weiter weg.
func _is_land_drawn() -> bool:
	var tasks: Dictionary = VoxelEngine.get_stats()["tasks"]
	return int(tasks["meshing"]) + int(tasks["main_thread"]) < MapView.BACKLOG \
		and (_interaction.world == null or _interaction.world.is_visible_around(global_position, SIGHT))


## Stecken Füße oder Kopf in einem Block?
func _is_in_block() -> bool:
	var world: WorldAccess = _interaction.world
	return world != null and [0.1, BODY_HEIGHT - 0.1].any(func(up: float) -> bool:
		return world.is_solid(Vector3i((global_position + Vector3.UP * up).floor())))
