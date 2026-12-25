class_name Finds
extends Node3D
## Etwas zu entdecken: Zur genannten Minute steigt irgendwo Rauch auf. Dort steht ein Lager mit einer Kiste ("finds" in data/world.json).
## Der Platz kommt aus der Zahl der Welt und davon, wo der Spieler wohnt. Die Welt von früher hat keine Zahl und darum keine Funde.
## "find_site" sagt, wie ein Lager aussieht: "size" (quadratisch), "model", "light" und "solid" wie in data/buildings.json, dazu "fire" (dort steigt
## der Rauch auf) und "chest" (die Kiste), beide in Blöcken ab Mitte der Grundfläche. Das Teil "lid" ist ihr Deckel. Ein Fund kann unter "site"
## ein eigenes Lager nennen. "find_smoke": die Farben des Rauchs von unten nach oben, je [Alter 0 bis 1, am Tag, in der Nacht].
## Manche haben Wachen ("guards": Einheit aus data/units.json -> Anzahl). Sie sind ein drittes Volk, die Räuber, und nur dem Spieler feind.

signal pointed(text: String)  ## was E gerade täte, für den Hinweis am Fadenkreuz; "" = nichts

const COLUMN: PackedScene = preload("res://scenes/buildings/smoke_column.tscn")
const APART: float = 40.0  ## so weit ist ein Fund von allen Häusern, von den anderen Funden und von der Figur weg, wenn er auftaucht
const REST: float = 10.0  ## Sekunden nach dem Start oder Laden ohne Meldung: Da steht oben links noch, worum es geht
const PAUSE: float = 120.0  ## Sekunden zwischen zwei Meldungen. In einem Spielstand von früher ist oft mehreres zugleich fällig
const REACH: float = 4.0  ## so nah muss die Figur an der Kiste stehen
const CHEST := Vector3(1.4, 1.0, 1.1)  ## so groß ist sie zum Zielen, etwas mehr als zu sehen ist
const LID_OPEN: float = -105.0  ## Grad
const GUARDS_COME: float = 60.0  ## Wachen stehen erst da, wenn die Figur so nah ist (dort ist das Gelände geladen) …
const GUARDS_GO: float = 90.0  ## … und verschwinden, wenn sie so weit weg ist. Gemerkt wird nur, wie viele noch leben
const THINK: float = 0.5  ## so oft (Sekunden) entscheiden sie neu
const CLOSE: float = 4.0  ## wer einer Wache so nah kommt, den lässt sie nicht stehen, auch nicht auf dem Heimweg

## Kennung -> {"at" (untere Ecke; fehlt = in dieser Welt ist kein Platz dafür), "open" (die Kiste), "left" (Wache -> wie viele noch leben)}.
## So steht es im Spielstand. Wer hier fehlt, ist noch nicht aufgetaucht.
var state: Dictionary = {}

var _finds: Dictionary
var _site: Dictionary
var _items: Dictionary
var _world: WorldAccess
var _land: LandGenerator
var _village: Village
var _player: Player
var _tell: Callable  ## zeigt eine Meldung; false = gerade nicht möglich
var _add_guard: Callable  ## stellt eine Wache neben ein Lager, siehe World._add_guard
var _robbers: Village  ## das Volk der Wachen, nur dem Spieler feind; null in der friedlichen Welt
var _leash: float  ## so weit laufen sie jemandem nach, dann kehren sie um
var _posts: Dictionary[String, Dictionary] = {}  ## Kennung -> lebende Wache (Villager) -> ihr Platz am Feuer
var _think_left: float = 0.0
var _camps: Dictionary[String, Building] = {}  ## Kennung -> das Lager
var _smokes: Dictionary[String, GPUParticles3D] = {}  ## … und sein Rauch, solange die Kiste zu ist
var _colors: Array  ## "find_smoke" aus den Daten
var _ramp: Gradient  ## dieselbe für alle Säulen
var _night: float = -1.0
var _landmarks: Array[Node3D] = []  ## alle Lager, für Village.landmarks
var _overgrown: Array[Building] = []  ## Lager, auf deren Platz noch Gras und Blumen stehen
var _aimed: String = ""  ## der Fund, dessen Kiste die Figur anschaut
var _wait: float = REST  ## Sekunden bis zur nächsten Meldung
var _due: String = ""  ## dieser Fund sucht seinen Platz …
var _size: Vector3i  ## … so groß muss er sein …
var _columns: Array[Vector2i] = []  ## … noch in diesen Säulen von 16 × 16 Blöcken
var _rank: int  ## Platz der besten Landschaft bisher in "lands"
var _spot: Variant  ## die untere Ecke dort (Vector3i); null = noch keine


func setup(config: Dictionary, items: Dictionary, world: WorldAccess, village: Village, player: Player, tell: Callable, add_guard: Callable) -> void:
	_finds = config["finds"]
	_site = config["find_site"]
	_items = items
	_world = world
	_land = world.generator
	_village = village
	_player = player
	_tell = tell
	_add_guard = add_guard
	_leash = config["guard"]["leash"]
	_colors = config["find_smoke"]
	var column: GPUParticles3D = COLUMN.instantiate()
	_ramp = ((column.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient
	column.free()
	if not village.enemies.is_empty():
		_robbers = Village.new(0)
		_robbers.name = "Räuber"
		_robbers.is_foe = true
		_robbers.spares_houses = true
		_robbers.cloth = Color.html(config["guard"]["cloth"])
		_robbers.planner = village.planner  # nur, damit auch sie sich nach einem Kampf erholen
		_robbers.enemies = [village]
		village.enemies.append(_robbers)  # hinten: enemies[0] bleibt das Volk, das man besiegen muss
	for one: Village in [village] + village.enemies:
		one.landmarks = _landmarks


## Einmal je Bild. play_time: so viele Sekunden wurden in dieser Welt schon gespielt.
func tick(delta: float, play_time: float) -> void:
	for id: String in state:
		if _finds.has(id) and state[id].has("at") and not _camps.has(id):
			_pitch(id, true)  # aus dem Spielstand
	for camp: Building in _overgrown.duplicate():
		if _world.is_area_loaded(camp.get_aabb().grow(1.0)):  # da ist die Figur noch weit weg
			_overgrown.erase(camp)
			_mow(camp)
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = THINK
		for id: String in _camps:
			_lead(id)
	_wait -= delta
	if _wait <= 0.0 and not _player.untargetable:  # tot, oder die Leistungs-Probe läuft
		_announce(play_time)
	var aimed: String = _chest_in_sight()
	if aimed != _aimed:
		_aimed = aimed
		pointed.emit("" if aimed.is_empty() else "{interact}: Kiste öffnen")


## Nachts (night = 1) glimmt das Feuer und beleuchtet seinen Rauch von unten: Sonst fände man ihn im Dunkeln nicht.
func shine(night: float) -> void:
	for id: String in _smokes:
		_camps[id].shine(night if _smokes[id].emitting else 0.0)
	if night == _night:
		return
	_night = night
	_ramp.offsets = PackedFloat32Array(_colors.map(func(row: Array) -> float: return row[0]))
	_ramp.colors = PackedColorArray(_colors.map(func(row: Array) -> Color: return Color.html(row[1]).lerp(Color.html(row[2]), night)))


## Das nächste Lager, dessen Kiste noch zu ist; null = es gibt gerade keins.
func nearest(from: Vector3) -> Building:
	var best: Building = null
	for id: String in _camps:
		if not state[id]["open"] and (best == null or _camps[id].position.distance_to(from) < best.position.distance_to(from)):
			best = _camps[id]
	return best


## Die Figur drückt E. false = hier ist nichts zu öffnen.
func open_chest() -> bool:
	var id: String = _aimed
	if id.is_empty():
		return false
	if _posts[id].keys().any(func(guard: Villager) -> bool: return guard.global_position.distance_to(_camps[id].position) <= _leash):
		Sounds.ui("denied")
		_tell.call("Erst die Räuber besiegen")
		return true
	_aimed = ""  # sonst gäbe ein zweites E im selben Bild die Beute noch einmal
	pointed.emit("")
	var find: Dictionary = _finds[id]
	var lid: Node3D = _camps[id].find_child("lid", true, false)
	state[id]["open"] = true
	_smokes[id].emitting = false  # was schon aufgestiegen ist, verweht
	create_tween().tween_property(lid, "rotation_degrees:x", LID_OPEN, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sounds.at("chest", lid.global_position)
	var gain: Dictionary = find["loot"].duplicate()
	_village.give_back(gain)
	if find.has("points"):
		gain[CostRow.POINTS] = find["points"]
		_village.research.add_points(find["points"])
	_village.research.notice("find", id)  # vor der Meldung: Was in der Kiste war, muss stehen bleiben
	_tell.call("Gefunden: %s. Alles liegt jetzt im Lager." % BuildMode.cost_text(gain, _items))
	return true


## Der nächste fällige Fund sucht sich über ein paar Bilder seinen Platz. Mit der Meldung ist er da.
func _announce(play_time: float) -> void:
	if _due.is_empty():
		for id: String in _finds:
			if not state.has(id) and play_time >= float(_finds[id]["minute"]) * 60.0:
				_begin(id)
				return
	elif not _columns.is_empty():
		_search(_columns.pop_back())
	elif _spot == null:
		state[_due] = {"open": true}
		_due = ""
	elif not _is_free(_spot):
		_begin(_due)  # während er suchte oder wartete, hat dort jemand gebaut
	else:
		var find: Dictionary = _finds[_due]
		var peaceful: bool = _village.enemies.is_empty()
		if _tell.call(find.get("calm_text", find["text"]) if peaceful else find["text"]):
			Sounds.ui("find")
			state[_due] = {"at": _spot, "open": false, "left": {} if peaceful else find.get("guards", {}).duplicate()}
			_pitch(_due, false)
			_due = ""
			_wait = PAUSE


## Stellt das Lager hin, vorn zum Dorf des Spielers. burning: Der Rauch steht schon am Himmel, sonst steigt er jetzt erst auf.
func _pitch(id: String, burning: bool) -> void:
	var site: Dictionary = _site_of(id).merged({"name": _finds[id]["name"]})
	var corner: Vector3i = state[id]["at"]
	var home: Vector2 = Vector2(_land.sites[0]) - Vector2(corner.x, corner.z)
	var camp: Building = load("res://scenes/buildings/building.tscn").instantiate()  # BuildMode.BUILDING_SCENE ergäbe hier einen Ring beim Einlesen
	add_child(camp)
	camp.setup(id, site, corner, false, null, posmod(roundi(atan2(home.x, home.y) / (PI / 2.0)), 4))
	_camps[id] = camp
	_posts[id] = {}
	_landmarks.append(camp)
	_overgrown.append(camp)
	if state[id]["open"]:
		(camp.find_child("lid", true, false) as Node3D).rotation_degrees.x = LID_OPEN
		return
	_smokes[id] = COLUMN.instantiate()
	_smokes[id].position = _on_site(camp, "fire")
	_smokes[id].preprocess = _smokes[id].lifetime if burning else 0.0
	camp.add_child(_smokes[id])
	_smokes[id].emitting = true


## Wer in Sicht kommt, den greifen die Wachen von selbst an (Unit._look_out). Hier steht nur, wann sie da sind und wann sie umkehren.
func _lead(id: String) -> void:
	var camp: Building = _camps[id]
	var posts: Dictionary = _posts[id]
	var away: float = camp.position.distance_to(_player.position)
	if away > GUARDS_GO:
		for guard: Villager in posts:
			_robbers.units.erase(guard)
			guard.queue_free()
		posts.clear()
	elif posts.is_empty() and away < GUARDS_COME and _world.is_area_loaded(camp.get_aabb().grow(2.0)):
		_post_guards(id)
	if posts.is_empty():
		return
	var foes: Array[Node3D] = Combat.targets_of([_village], false)
	for guard: Villager in posts:
		var post: Vector3 = posts[guard]
		var close: Node3D = Combat.nearest(foes, guard.global_position, CLOSE)
		if close != null:
			if not guard.is_attacking():
				guard.order_attack(close)
		elif guard.is_attacking():
			if guard.global_position.distance_to(post) > _leash:
				guard.order_move(post)  # sieht unterwegs niemanden mehr: Sonst drehte er am Ende der Leine ständig um
		elif guard.is_idle():
			if guard.global_position.distance_to(post) > 1.5:
				guard.order_advance(post)
			else:
				guard.face(camp.to_global(_on_site(camp, "fire")))


## Stellt alle, die noch leben, im Halbkreis vor das Feuer. Hinter ihm steht das Zelt.
func _post_guards(id: String) -> void:
	var camp: Building = _camps[id]
	var left: Dictionary = state[id]["left"]
	var living: Array[String] = []
	for unit_id: String in left:
		for i: int in int(left[unit_id]):
			living.append(unit_id)
	for i: int in living.size():
		var angle: float = deg_to_rad(210.0) * ((i + 0.5) / living.size() - 0.5)
		var wish: Vector3 = camp.to_global(_on_site(camp, "fire") + Vector3(sin(angle), 0.0, cos(angle)) * 3.0)
		var guard: Villager = _add_guard.call(_robbers, living[i], camp, wish)
		if guard == null:
			continue  # rundherum ist alles verstellt
		_posts[id][guard] = guard.global_position
		guard.died.connect(func() -> void:
			_posts[id].erase(guard)
			left[living[i]] -= 1)


## Gras und Blumen auf seinem Platz.
func _mow(camp: Building) -> void:
	for x: int in range(camp.origin.x, camp.origin.x + camp.size.x):
		for z: int in range(camp.origin.z, camp.origin.z + camp.size.z):
			if _world.is_flora(Vector3i(x, camp.origin.y, z)):
				_world.remove(Vector3i(x, camp.origin.y, z))


## Der Fund, dessen geschlossene Kiste im Fadenkreuz und in Reichweite ist; "" = keiner.
func _chest_in_sight() -> String:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _player.untargetable or not _player.is_aiming():
		return ""
	for id: String in _camps:
		var chest: Vector3 = _camps[id].to_global(_on_site(_camps[id], "chest"))
		if state[id]["open"] or chest.distance_to(_player.position) > REACH:
			continue
		var hit: Variant = AABB(chest - CHEST / 2.0, CHEST).intersects_ray(camera.global_position, -camera.global_basis.z)
		if hit != null and _world.raycast(camera.global_position, -camera.global_basis.z, camera.global_position.distance_to(hit)) == null:
			return id
	return ""


func _site_of(id: String) -> Dictionary:
	return _finds[id].get("site", _site)


## Stelle im Lager ("fire" oder "chest"), von der Mitte des Knotens aus.
static func _on_site(camp: Building, what: String) -> Vector3:
	var at: Array = camp.data[what]
	return Vector3(at[0], at[1] - camp.size.y / 2.0, at[2])


func _begin(id: String) -> void:
	_due = id
	_size = Building.size_of(_site_of(id))
	_rank = 1 << 20
	_spot = null
	var home: Vector2 = _home()
	var ring: Array = _finds[id]["distance"]
	var reach: int = ceili(ring[1])
	for x: int in range((floori(home.x) - reach) >> 4, ((floori(home.x) + reach) >> 4) + 1):
		for z: int in range((floori(home.y) - reach) >> 4, ((floori(home.y) + reach) >> 4) + 1):
			var distance: float = home.distance_to(Vector2(x, z) * LandGenerator.PART + Vector2.ONE * LandGenerator.PART / 2.0)
			if distance > ring[0] - LandGenerator.PART and distance < ring[1] + LandGenerator.PART:
				_columns.append(Vector2i(x, z))
	var number: int = _land.seed_of("finds " + id)  # eigener Zufall je Fund: Ein neuer verschiebt keinen anderen
	_columns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash(Vector3i(a.x, a.y, number)) < hash(Vector3i(b.x, b.y, number)))


## Sucht in einer Säule weiter. Alle in einem Bild wären ein Ruckler, denn die Höhen der fernen kennt noch niemand.
func _search(column: Vector2i) -> void:
	var part: LandGenerator.Part = _land.part_at(column.x, column.y)
	var lands: Array = _finds[_due]["lands"]
	for z: int in range(1, LandGenerator.PART - _size.z):
		for x: int in range(1, LandGenerator.PART - _size.x):
			if not _is_level(part, x, z):
				continue
			var corner := Vector3i(column.x * LandGenerator.PART + x, part.heights[z * LandGenerator.PART + x] + 1, column.y * LandGenerator.PART + z)
			var rank: int = lands.find(_land.land_name(corner.x + _size.x / 2, corner.z + _size.z / 2))
			if rank < 0:
				rank = lands.size()  # lieber in einer anderen Landschaft als gar nicht
			if rank < _rank and _is_free(corner):
				_rank = rank
				_spot = corner
				if rank == 0:
					_columns.clear()
					return


## Ist der Boden hier eben und trocken, und kommt man von allen Seiten heran?
func _is_level(part: LandGenerator.Part, from_x: int, from_z: int) -> bool:
	var ground := Rect2i(from_x, from_z, _size.x, _size.z)
	var y: int = part.heights[from_z * LandGenerator.PART + from_x]
	for z: int in range(from_z - 1, ground.end.y + 1):
		for x: int in range(from_x - 1, ground.end.x + 1):
			var i: int = z * LandGenerator.PART + x
			if part.wet[i] == 1 or absi(part.heights[i] - y) > (0 if ground.has_point(Vector2i(x, z)) else 1):
				return false
	return true


## Liegt der Platz mit dieser unteren Ecke im Ring, weit genug weg von allen, frei von Bäumen, und hat dort noch niemand gegraben oder gebaut?
func _is_free(corner: Vector3i) -> bool:
	var middle := Vector2(corner.x + _size.x / 2.0, corner.z + _size.z / 2.0)
	var ring: Array = _finds[_due]["distance"]
	var distance: float = middle.distance_to(_home())
	if distance < ring[0] or distance > ring[1] or middle.distance_to(_flat(_player.position)) < APART:
		return false
	if _land.sites.any(func(site: Vector2i) -> bool: return middle.distance_to(site) < APART):
		return false
	if _village.all_buildings().any(func(building: Building) -> bool: return middle.distance_to(_flat(building.position)) < APART):
		return false
	var ground := Rect2i(corner.x - 1, corner.z - 1, _size.x + 2, _size.z + 2)
	for x: int in range(ground.position.x >> 3, (ground.end.x - 1 >> 3) + 1):
		for z: int in range(ground.position.y >> 3, (ground.end.y - 1 >> 3) + 1):
			var tree: Dictionary = _land.tree_in_cell(x, z)
			if not tree.is_empty() and Rect2i(tree["base"].x, tree["base"].z, 1, 1).grow(tree["reach"]).intersects(ground):
				return false
	return not range(corner.y - 2 >> 4, (corner.y + _size.y >> 4) + 1).any(func(y: int) -> bool:
		return _world.saved_sections.has(Vector3i(corner.x >> 4, y, corner.z >> 4)))


## Von hier aus zählt die Entfernung: vom Hauptlager, davor vom Start.
func _home() -> Vector2:
	return Vector2(_land.sites[0]) if _village.main_building == null else _flat(_village.main_building.position)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
