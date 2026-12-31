class_name Building
extends StaticBody3D
## Ein Gebäude: Kasten mit Kollision. Größe, Farbe und Bauzeit aus data/buildings.json.
## Aussehen: "model" nennt Teile aus assets/buildings/ – {"part", "at" (Blöcke ab Mitte der Grundfläche),
## "scale" (Zahl oder [x, y, z]), "turn" (Grad)}. Ohne "model" bleibt der einfarbige Kasten.
## Als Baustelle (as_site) wächst es mit dem Baufortschritt Schicht für Schicht von unten nach oben und trägt ein Gerüst.
## "smoke" (Blöcke ab Mitte der Grundfläche): dort steigt Rauch auf, mit "recipe" nur, solange gearbeitet wird, sonst immer.
## "light": Laterne oder Feuer, "at" ebenso gemessen. Es leuchtet vom Abend bis zum Morgen, sobald das Gebäude fertig ist.
## "ranged": Es schießt auf Angreifer, mit "damage", "attack_range" (Blöcke ab der Mitte) und "attack_cooldown" (Sekunden). Das Geschoss startet
## bei "at", ebenso gemessen. Wer näher steht als "min_range", ist ihm zu nah.
## Heißt ein Teil des Modells "barrel", dreht es sich zum Ziel, und "at" ist seine Mündung, wenn es nach vorn zeigt. Mit "flash" (Größe in
## Blöcken) kommen dort Feuer und Rauch heraus.
## "passage": Tor. Die Spalten von der ersten bis zur letzten genannten (gezählt über die Breite) sind für das eigene Volk offen, PASSAGE_HEIGHT
## Blöcke hoch. Alle anderen stoßen dort an. Die Teile "leaf_left" und "leaf_right" gehen auf, wenn jemand kommt.
## Heißt ein Teil des Modells "wheel", dreht es sich bei der Arbeit.
## "solid": Nur gegen diese Kästen stößt man, je [x, z, Breite, Tiefe, Höhe] ab Mitte der Grundfläche. Ohne ist der ganze Grundriss fest.
## "portal": Das Große Portal, siehe Portal.

signal finished
signal destroyed

const SITE_ALPHA: float = 0.4  ## Baustelle des einfarbigen Kastens
const SITE_START: float = 0.3  ## so viele Blöcke hoch steht jede Baustelle von Anfang an: Sockel und Pfosten
const PART_DIR: String = "res://assets/buildings/"
const SMOKE: PackedScene = preload("res://scenes/buildings/smoke.tscn")
const WHEEL_SPEED: float = 0.7  ## Drehung des Mühlrads, Bogenmaß je Sekunde
const SCAN_SECONDS: float = 0.5  ## so oft hält ein Turm Ausschau, solange kein Angreifer da ist
const BARREL_SPEED: float = 3.0  ## Drehung eines Rohrs, Bogenmaß je Sekunde
const BARREL_OFF: float = 0.1  ## so weit darf es noch danebenzeigen, wenn es schießt
const PASSAGE_HEIGHT: int = 3
const OWN_GATE: int = 8  ## Kollisions-Ebene im Durchgang der Tore des Spielers, daran stoßen Gegner (mask_of)
const FOE_GATE: int = 16  ## … und der Tore seiner Gegner, daran stößt er
const GATE_LOOK_SECONDS: float = 0.2  ## so oft sieht ein Tor nach, ob jemand kommt
const GATE_SWING_SECONDS: float = 0.45
const GATE_STAY_SECONDS: float = 1.0  ## so lange bleibt es hinter dem Letzten offen
const GATE_REACH: float = 130.0  ## so lang darf der Weg über ein Tor höchstens sein (Luftlinie hin und weiter), weiter kennt es die Gegend nicht
const MAP_STEP: int = 200  ## so viele Felder je Bild wächst die Karte eines Tors (gemessen 25 µs je Feld), nur wenn jemand sie braucht
const MAP_SECONDS: float = 30.0  ## älter glaubt man ihr nicht mehr, dass kein Weg hinführt

static var _towers: int = 0  ## so viele Türme gab es schon, siehe setup

var building_id: String
var data: Dictionary
var origin: Vector3i  ## untere Ecke (kleinstes x, y, z) in Block-Koordinaten
var size: Vector3i  ## wie es steht, also gedreht
var turn: int = 0  ## Vierteldrehungen, 0 bis 3. Der ganze Knoten dreht sich: Was an ihm hängt, rechnet mit der ungedrehten Größe
var progress: float = 1.0  ## 0 = gerade begonnen, 1 = fertig
var village: Village  ## wem es gehört (null in Tests)
var health: float = 1.0
var max_health: float = 1.0

var train_queue: Array[String] = []  ## Einheiten (id aus units.json), die noch ausgebildet werden; bezahlt sind sie schon
var calm: float = 0.0  ## Sekunden seit dem letzten Treffer (zählt die Welt)
var waiting: int = 0  ## so viele Leute aus "spawns" warten noch auf einen Platz im Dorf (die hintersten der Liste)
var portal: Portal  ## null = keins

var _material: StandardMaterial3D
var _model: Node3D  ## Teile aus "model"; null = einfarbiger Kasten
var _badge: Node3D  ## woran man am Umriss sieht, welchem Volk es gehört (ai.json, "houses"); null = nichts
var _smoke: GPUParticles3D  ## null = raucht nie
var _light: OmniLight3D  ## null = leuchtet nie
var _wheel: Node3D  ## null = hat kein Rad
var _top: float  ## sichtbare Höhe über dem Boden, ohne _badge
var _train_time: float = 0.0  ## Sekunden Ausbildung der vordersten Einheit
var _recipe_time: float = 0.0  ## Sekunden seit Beginn des laufenden Durchgangs
var _paid: float = 0.0  ## so viel Leben ist schon bezahlt, aber noch nicht repariert
var _shot_left: float = 0.0  ## Sekunden, bis ein Turm wieder schießt oder Ausschau hält
var _muzzle: Node3D  ## hier fliegen seine Geschosse los, nach -Z; null = es schießt nie
var _barrel: Node3D  ## null = hat kein Rohr, das sich dreht
var _aim: float = 0.0  ## dorthin dreht es sich
var _turns_to: int = 0  ## … zu diesem Feind (Kennung), solange es noch nicht geschossen hat
var _passage: StaticBody3D  ## Durchgang eines Tors; null = kein Tor
var _frame: Array[CollisionShape3D] = []  ## was vom Kasten bleibt, wenn das Tor fertig ist: Pfeiler und Sturz
var _lane: Array[Vector2i] = []  ## Spalten (x, z) des Durchgangs in der Welt
var _leaves: Array[Node3D] = []  ## die zwei Flügel
var _open: float = 0.0  ## 0 = zu, 1 = ganz offen; nur fürs Auge
var _stay_left: float = 0.0  ## Sekunden, die es noch offen bleibt
var _look_left: float = 0.0
var _map: Pathfinder  ## Wege rund ums Tor (way); null = noch hat niemand danach gefragt
var _map_age: float = 0.0
var _health_bar: MeshInstance3D
var _solid: Array[AABB] = []  ## seine festen Teile in der Welt, wenn man zwischen ihnen hindurchgehen kann ("solid")
var _gaps: Array[Vector2i] = []  ## Spalten (x, z) seines Grundrisses, durch die man gehen kann ("solid")


func setup(id: String, building_data: Dictionary, corner: Vector3i, as_site: bool = false, owner_village: Village = null,
		quarter_turns: int = 0) -> void:
	village = owner_village
	building_id = id
	data = building_data
	origin = corner
	turn = quarter_turns
	size = size_of(building_data, turn)
	position = Vector3(origin) + Vector3(size) / 2.0
	rotation_degrees.y = 90.0 * turn
	var box := BoxMesh.new()
	box.size = Vector3(size_of(building_data))
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color.html(String(building_data.get("color", "#ffffff"))) * (Color.WHITE if village == null else village.cloth)
	box.material = _material
	($Mesh as MeshInstance3D).mesh = box
	var parts: Variant = building_data.get("model")
	_model = build_model(parts if parts is Array else [])
	_top = size.y if _model == null else maxf(size.y, Models.bounds_of(_model).end.y)
	var extra: Dictionary = {} if village == null else village.nation.get("houses", {}).get(id, {})
	if _model != null:
		($Mesh as MeshInstance3D).visible = false
		_badge = build_model([extra])
		if _badge != null:
			_model.add_child(_badge)
		_model.position.y = -size.y / 2.0  # die Teile stehen auf dem Boden, der Kasten hängt um seine Mitte
		if village != null:
			Models.dye(_model, village.cloth)
		add_child(_model)
		_wheel = _model.find_child("wheel", true, false) as Node3D
	var smoke: Variant = extra.get("smoke", building_data.get("smoke"))
	if smoke != null:
		_smoke = SMOKE.instantiate()
		_smoke.position = _spot(smoke)
		add_child(_smoke)
	if building_data.has("light"):
		_light = Lights.create(building_data["light"])
		_light.position = _spot(building_data["light"]["at"])
		_light.visible = false
		add_child(_light)
	if building_data.has("ranged"):
		_towers += 1
		_shot_left = SCAN_SECONDS * fposmod(_towers * 0.618, 1.0)  # jeder fängt versetzt an: Schössen zwei im selben Bild, klänge es wie einer
		_muzzle = Node3D.new()
		add_child(_muzzle)
		_barrel = null if _model == null else _model.find_child("barrel", true, false) as Node3D
		_point(0.0)
	var shape := BoxShape3D.new()
	shape.size = box.size
	($Collision as CollisionShape3D).shape = shape
	if building_data.has("passage"):
		_make_passage()
	if building_data.has("solid"):
		_open_up()
	if building_data.has("portal"):
		portal = Portal.new(self)
		add_child(portal)
	progress = 0.0 if as_site and build_time() > 0.0 else 1.0
	_show_progress()
	max_health = float(building_data.get("health", 100.0))
	health = max_health
	_health_bar = Combat.make_health_bar(box.size.x, village)
	_health_bar.position.y = (_top if _badge == null else maxf(_top, Models.bounds_of(_badge).end.y)) - size.y / 2.0 + 0.5
	add_child(_health_bar)


## Der Durchgang ist ein eigener Körper: Das eigene Volk spürt ihn nicht (mask_of), er steht und fällt aber mit dem Tor.
func _make_passage() -> void:
	var whole := Vector3(size_of(data))
	var first: int = int(data["passage"][0])
	var after: int = int(data["passage"][-1]) + 1
	for part: AABB in [AABB(Vector3.ZERO, Vector3(first, whole.y, whole.z)), AABB(Vector3(after, 0, 0), Vector3(whole.x - after, whole.y, whole.z)),
			AABB(Vector3(first, PASSAGE_HEIGHT, 0), Vector3(after - first, whole.y - PASSAGE_HEIGHT, whole.z))]:
		_frame.append(_add_shape(self, part))
	_passage = StaticBody3D.new()
	_passage.collision_mask = 0
	add_child(_passage)
	_add_shape(_passage, AABB(Vector3(first, 0, 0), Vector3(after - first, PASSAGE_HEIGHT, whole.z)))
	for x: int in range(first, after):
		for z: int in int(whole.z):
			var middle: Vector3 = transform * (Vector3(x + 0.5, 0.0, z + 0.5) - whole / 2.0)
			_lane.append(Vector2i(floori(middle.x), floori(middle.z)))
	for leaf: String in ["leaf_left", "leaf_right"] if _model != null else []:
		_leaves.append(_model.find_child(leaf, true, false))


## Fester Kasten an body. part: Blöcke ab der unteren linken Ecke des ungedrehten Gebäudes.
func _add_shape(body: StaticBody3D, part: AABB) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = part.size
	node.shape = box
	node.position = part.get_center() - Vector3(size_of(data)) / 2.0
	body.add_child(node)
	return node


## Woran sich die Leute eines Volkes stoßen: an der Welt und an fremden Toren, an den eigenen nicht.
static func mask_of(owner_village: Village) -> int:
	return 1 | (OWN_GATE if owner_village != null and owner_village.is_foe else FOE_GATE)


## Nur die Kästen aus "solid" sind fest. Wo zwischen ihnen ein Mensch Platz hat, führt auch die Wegsuche hindurch.
func _open_up() -> void:
	($Collision as CollisionShape3D).disabled = true
	var middle := Vector3(size_of(data)) / 2.0
	for part: Array in data["solid"]:
		var wide := Vector3(part[2], part[4], part[3])
		var shape: CollisionShape3D = _add_shape(self, AABB(Vector3(part[0] + middle.x, 0.0, part[1] + middle.z) - Vector3(wide.x, 0.0, wide.z) / 2.0, wide))
		_solid.append(transform * AABB(shape.position - wide / 2.0, wide))
	for x: int in range(origin.x, origin.x + size.x):
		for z: int in range(origin.z, origin.z + size.z):
			var at: Vector3 = transform.affine_inverse() * Vector3(x + 0.5, origin.y, z + 0.5)
			if not data["solid"].any(func(part: Array) -> bool: return absf(at.x - part[0]) < part[2] / 2.0 + Villager.BODY_RADIUS \
					and absf(at.z - part[1]) < part[3] / 2.0 + Villager.BODY_RADIUS):
				_gaps.append(Vector2i(x, z))


## Für den Spielstand: was sich an einem Gebäude ändert (alles andere steht in buildings.json).
func save_state() -> Dictionary:
	var state: Dictionary = {"id": building_id, "origin": origin, "turn": turn, "progress": progress, "health": health, "max_health": max_health,
		"paid": _paid, "queue": train_queue.duplicate(), "train_time": _train_time, "recipe_time": _recipe_time, "waiting": waiting, "calm": calm}
	if portal != null:
		state["portal"] = portal.left
	return state


## Nach setup(): Baufortschritt, Leben und Warteschlange aus dem Spielstand.
func load_state(state: Dictionary) -> void:
	progress = clampf(float(state.get("progress", 1.0)), 0.0, 1.0)
	# Als Anteil, damit ein heiles Gebäude heil bleibt, wenn sich "health" in den Daten ändert. Stände von früher nennen kein
	# volles Leben: Damals war es die Zahl, nach der sich jetzt noch die Erfahrung richtet.
	var full: float = float(state.get("max_health", worth()))
	health = clampf(max_health * float(state.get("health", full)) / full, 1.0, max_health)
	_paid = clampf(max_health * float(state.get("paid", 0.0)) / full, 0.0, max_health - health)
	train_queue.assign(state.get("queue", []))
	_train_time = float(state.get("train_time", 0.0))
	_recipe_time = float(state.get("recipe_time", 0.0))
	waiting = clampi(int(state.get("waiting", 0)), 0, (data.get("spawns", []) as Array).size())
	calm = float(state.get("calm", 60.0))  # Stände von früher nennen es nicht: Mit 0 hieße es mitten im Angriff gleich „Hauptlager in Gefahr!“
	if portal != null:
		portal.load_state(float(state.get("portal", Portal.OFF)))
	_show_progress()
	Combat.show_health(_health_bar, health / max_health, village)


## So viel Leben zählt für die Erfahrung, wenn es fällt: "worth" aus buildings.json, sonst das volle Leben.
func worth() -> float:
	return float(data.get("worth", max_health))


## Treffer (auch auf Baustellen). Bei 0 Leben verschwindet das Gebäude; was es dem Dorf brachte, entfällt.
func take_damage(amount: float, attacker: Node3D = null, strength: float = 1.0) -> void:
	if health <= 0.0:
		return
	Combat.sound_battle(self, village, attacker)
	calm = 0.0
	health -= Combat.damage_after_armor(amount, 0.0, strength) / (1.0 if village == null else village.stat("toughness", 1.0))
	Combat.show_health(_health_bar, health / max_health, village)
	if Sounds.at("building_destroyed" if health <= 0.0 else "hit_building", global_position) and health > 0.0 and attacker != null:
		Effects.knock(get_aim_aabb(), attacker.global_position + Vector3.UP)
	if health <= 0.0:
		_sink()
		if village != null:
			village.remove_building(self)
		destroyed.emit()
		queue_free()


func _sink() -> void:
	if portal != null:
		portal.break_off()
	Effects.collapse(_model, get_aim_aabb())


## Was Abreißen dem Dorf zurückgibt: eine Baustelle alles, ein fertiges Haus den Anteil "demolish_share" (work.json), je Rohstoff abgerundet.
func refund() -> Dictionary:
	return _cost_part(float(village.planner.config["demolish_share"]) if is_finished() else 1.0)


## share vom Baupreis: je Rohstoff extra dazu, dann abgerundet (extra 0.5 rundet also wie gewohnt). Wovon nichts bleibt, der fehlt.
func _cost_part(share: float, extra: float = 0.0) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in data.get("cost", {}):
		var amount: int = floori(int(data["cost"][item_id]) * share + extra)
		if amount > 0:
			result[item_id] = amount
	return result


## Warum der Spieler dieses Gebäude (noch) nicht abreißen darf; "" = es geht. Einen Bau abbrechen darf er immer.
func demolish_problem() -> String:
	if is_dropoff() and not village.buildings.any(func(other: Building) -> bool: return other != self and other.is_dropoff()):
		return "Dein letztes Lager kannst du nicht abreißen"  # damit wäre das Spiel verloren
	if portal != null and portal.left > 0.0:
		return "Erst wenn die fünf Minuten um sind"
	return "" if train_queue.is_empty() else "Erst wenn die Ausbildung fertig ist"


## Reißt es ab, bei einer Baustelle: bricht den Bau ab. Gibt zurück, was dafür in den Dorf-Vorrat kam. Wer hier gerade baut oder angreift,
## merkt es wie bei einem zerstörten.
func demolish() -> Dictionary:
	var back: Dictionary = refund()
	village.give_back(back)
	if is_finished():
		Sounds.at("building_destroyed", global_position)
	else:
		Sounds.ui("build")
	health = 0.0
	_sink()
	village.remove_building(self)
	queue_free()
	return back


## Regeln zum Reparieren aus work.json ("repair"); ohne sie repariert niemand (Tests ohne Planer).
func _repair_rule() -> Dictionary:
	return {} if village == null or village.planner == null else village.planner.config.get("repair", {})


## Ist der letzte Treffer lange genug her? Sonst wäre ein Lager für kleine Trupps unbesiegbar: Zwei Leute reparieren schneller, als vier
## Keulenkämpfer zuschlagen.
func is_calm() -> bool:
	return calm >= float(_repair_rule().get("calm_seconds", INF))


func is_damaged() -> bool:
	return is_finished() and health < max_health


## Was das Reparieren noch kostet: der halbe Baupreis ("cost_share") mal dem Anteil des Lebens, der fehlt und noch nicht bezahlt ist.
func repair_cost() -> Dictionary:
	return _cost_part(float(_repair_rule().get("cost_share", 0.0)) * (max_health - health - _paid) / max_health, 0.5)


## Warum gerade niemand reparieren kann; "" = es kann losgehen oder weitergehen. Bezahlt wird nur aus dem Dorf-Vorrat.
func repair_problem(items: Dictionary = {}) -> String:
	if not is_calm():
		return GameData.say("Repariert wird, sobald %d Sekunden lang niemand angreift.") % int(_repair_rule().get("calm_seconds", 0))
	var lacking: Dictionary = {} if _paid > 0.0 else village.missing(repair_cost(), null)
	return "" if lacking.is_empty() else GameData.say("Reparieren geht nicht. %s") % BuildMode.missing_text(lacking, items)


## Gibt es hier für Leute etwas zu tun: bauen, oder reparieren und es geht gerade?
func needs_work() -> bool:
	return health > 0.0 and (not is_finished() or (is_damaged() and repair_problem().is_empty()))


## Leben zurück, durch Leute (add_work) oder eine Fähigkeit der Figur.
func heal(amount: float) -> void:
	if health > 0.0:
		health = minf(health + amount, max_health)
		_paid = minf(_paid, max_health - health)
		Combat.show_health(_health_bar, health / max_health, village)


## Sekunden, die ein Arbeiter allein zum Bauen braucht (0 = sofort fertig).
func build_time() -> float:
	return float(data.get("build_time", 0.0))


func is_finished() -> bool:
	return progress >= 1.0


## Rezept aus buildings.json ("recipe": input, output, seconds), z. B. Schmelze: Erz + Holz → Bronze.
## Läuft nur, wenn das Gebäude fertig ist und alles da ist (erst Dorf-Vorrat, dann Inventar der Figur);
## sonst wartet es. Ergebnis kommt in den Dorf-Vorrat. true = ein Durchgang ist fertig geworden.
## "keep": So viel bleibt danach im Dorf-Vorrat liegen, und das Inventar der Figur zählt nicht mit (der Markt verkauft nur, was übrig ist).
## "or": ein zweites Ergebnis zur Wahl. Gemacht wird, wovon der Vorrat für weniger Durchgänge reicht (der Markt gibt Holz oder Eisen).
func tick_recipe(delta: float, village: Village, inventory: Inventory) -> bool:
	var recipe: Dictionary = data.get("recipe", {})
	if recipe.is_empty() or not is_finished():
		return false
	var input: Dictionary = recipe.get("input", {})
	var needed: Dictionary = input.duplicate()
	for item_id: String in recipe.get("keep", {}):
		needed[item_id] = int(needed.get(item_id, 0)) + int(recipe["keep"][item_id])
		inventory = null
	var working: bool = village.missing(needed, inventory).is_empty()
	_show_smoke(working)
	if not working:
		_recipe_time = 0.0
		return false
	if _wheel != null:
		_wheel.rotate_z(-delta * WHEEL_SPEED)
	_recipe_time += delta
	if _recipe_time < float(recipe.get("seconds", 10.0)):
		return false
	_recipe_time = 0.0
	village.pay(input, inventory)
	var output: Dictionary = recipe.get("output", {})
	var other: Dictionary = recipe.get("or", {})
	if not other.is_empty() and _rounds_in_stock(other, village) < _rounds_in_stock(output, village):
		output = other
	for item_id: String in output:
		village.add_stock(item_id, int(output[item_id]))
	return true


## Wie viele Durchgänge mit diesem Ergebnis schon im Vorrat liegen: 30 Holz sind sechs, wenn einer fünf bringt.
static func _rounds_in_stock(output: Dictionary, village: Village) -> float:
	return output.keys().map(func(item_id: String) -> float: return village.get_stock(item_id) / float(output[item_id])).min()


## Umwandeln per Knopf ("convert": input, output in buildings.json), z. B. Kristallschrein: 1 Kristall → 10 Mana.
## Bis zu times-mal (times < 0 = so oft es geht); bezahlt wie beim Bauen, Ergebnis in den Dorf-Vorrat.
## Gibt zurück, wie oft umgewandelt wurde.
func convert_items(times: int, village: Village, inventory: Inventory) -> int:
	var recipe: Dictionary = data.get("convert", {})
	var input: Dictionary = recipe.get("input", {})
	if not is_finished() or input.is_empty():
		return 0  # ohne Eingabe hätte „so oft es geht“ keine Grenze
	var most: int = convert_times(village, inventory)
	times = most if times < 0 else mini(times, most)
	if times > 0:  # in einem Rutsch: Jedes Bezahlen und jedes Einlagern frischt die Anzeige auf, bei 1000 Kristallen stand das Spiel eine Sekunde
		var cost: Dictionary = {}
		for item_id: String in input:
			cost[item_id] = int(input[item_id]) * times
		village.pay(cost, inventory)
		for item_id: String in recipe.get("output", {}):
			village.add_stock(item_id, int(recipe["output"][item_id]) * times)
	return times


## Wie oft hintereinander das ginge, mit allem aus Dorf und Inventar.
func convert_times(village: Village, inventory: Inventory) -> int:
	var input: Dictionary = data["convert"]["input"]
	return input.keys().map(func(item_id: String) -> int:
		return (village.get_stock(item_id) + (0 if inventory == null else inventory.count(item_id))) / int(input[item_id])).min()


## Warum diese Einheit hier (noch) nicht ausgebildet werden kann; leer = es geht.
## Gilt für Gebäude mit "opens": "training" und Einheiten, deren "trained_in" dieses Gebäude ist.
func train_problem(unit_id: String, units: Dictionary, items: Dictionary, inventory: Inventory) -> String:
	var unit: Dictionary = units.get(unit_id, {})
	if not is_finished() or String(data.get("opens", "")) != "training" or String(unit.get("trained_in", "")) != building_id:
		return "Wird hier nicht ausgebildet"
	if village.research != null:
		var locked: String = village.research.building_problem(unit)  # gleiche Angaben: "age" und "requires_tech"
		if not locked.is_empty():
			return locked
	if not village.has_room_for_unit():
		return village.room_problem()
	return BuildMode.missing_text(village.missing(unit.get("cost", {}), inventory), items)


## Bezahlt (wie beim Bauen) und reiht die Einheit ein. false (und nichts bezahlt), wenn es nicht geht.
func train(unit_id: String, units: Dictionary, items: Dictionary, inventory: Inventory) -> bool:
	if not train_problem(unit_id, units, items, inventory).is_empty():
		return false
	train_queue.append(unit_id)  # vor dem Bezahlen: wer auf "changed" hört, sieht den Platz schon vergeben
	village.pay(units[unit_id].get("cost", {}), inventory)
	return true


## Bildet die vorderste Einheit weiter aus. Gibt ihre id zurück, sobald sie fertig ist (sonst "").
func tick_training(delta: float, units: Dictionary) -> String:
	if train_queue.is_empty():
		return ""
	_train_time += delta
	if train_seconds_left(units) > 0.0:
		return ""
	_train_time = 0.0
	return train_queue.pop_front()


## So viele Sekunden dauert es, diese Einheit hier auszubilden.
func train_seconds(unit_id: String, units: Dictionary) -> float:
	return float(units.get(unit_id, {}).get("train_time", 10.0)) / (1.0 if village == null else village.stat("train_speed", 1.0))


## Sekunden, bis die vorderste Einheit fertig ist (0 ohne Warteschlange).
func train_seconds_left(units: Dictionary) -> float:
	return 0.0 if train_queue.is_empty() else maxf(0.0, train_seconds(train_queue[0], units) - _train_time)


## Liegt target in Reichweite dieses Turms? Andere Häuser und Baustellen erreichen nichts.
func covers(target: Node3D) -> bool:
	return data.has("ranged") and is_finished() and Combat.distance_to_box(global_position, Combat.box_of(target)) <= float(data["attack_range"])


## Ein Haus mit "ranged" schießt auf den nächsten Angreifer, den es sieht und der nicht zu nah ist, nie auf Gebäude. Bäume sind ihm nicht im Weg:
## Es kann nicht zur Seite gehen, und unter einem einzigen Blatt an der Mauer schlüge ein Mann es sonst ungestört ein.
func tick_tower(delta: float, world: WorldAccess) -> void:
	if _muzzle == null or not is_finished():
		return
	if _barrel != null:
		_point(rotate_toward(_barrel.rotation.y, _aim, BARREL_SPEED * delta))
	_shot_left -= delta
	if _shot_left > 0.0:
		return
	var eye: Vector3 = to_global(Vector3(0.0, _muzzle.position.y, 0.0))  # nicht die Mündung: Stünde vor der Krone ein Block, wäre er ringsum blind
	var foes: Array[Node3D] = Combat.targets_of(village.enemies, false).filter(func(foe: Node3D) -> bool:
		return Combat.is_alive(foe) and covers(foe) and Combat.has_sight(world, eye, Combat.box_of(foe).get_center(), true))
	var least: float = float(data.get("min_range", 0.0))
	# Zuerst der, auf den sich das Rohr eben gedreht hat: Sonst drehte es zwischen zweien, die umeinander laufen, nur hin und her. Dann wer frei steht:
	# Hinter der eigenen Burg flöge die Kugel sichtbar durch ihre Mauern.
	var target: Node3D = Combat.nearest(foes.filter(func(foe: Node3D) -> bool: return foe.get_instance_id() == _turns_to), global_position, INF, least)
	if target == null:
		target = Combat.nearest(foes.filter(_is_in_the_open.bind(eye)), global_position, INF, least)
	if target == null:
		target = Combat.nearest(foes, global_position, INF, least)
	_turns_to = 0
	if target != null and _barrel != null:
		var way: Vector3 = to_local(target.global_position)
		_aim = atan2(way.x, way.z)
		var off: float = absf(angle_difference(_barrel.rotation.y, _aim))
		if off > BARREL_OFF:  # erst drehen, dann schießen
			_shot_left += off / BARREL_SPEED
			_turns_to = target.get_instance_id()
			return
	_shot_left += SCAN_SECONDS if target == null else float(data["attack_cooldown"])  # += und nicht =: So bleiben zwei Türme versetzt
	if target == null:
		return
	var ranged: Dictionary = data["ranged"]
	Arrow.shoot(get_parent(), _muzzle.global_position, target, village.stat("tower_damage", float(data["damage"])), ranged, self, world)
	if ranged.has("flash"):
		MuzzleFlash.fire(_muzzle, Vector3.ZERO, float(ranged["flash"]))
		Effects.smoke(_muzzle.global_position, -_muzzle.global_basis.z)


## Steht auf der geraden Linie von eye zu foe kein anderes Haus des eigenen Dorfes?
func _is_in_the_open(foe: Node3D, eye: Vector3) -> bool:
	var goal: Vector3 = Combat.box_of(foe).get_center()
	return village.buildings.all(func(house: Building) -> bool: return house == self or house.get_aim_aabb().intersects_segment(eye, goal) == null)


## Dreht das Rohr und mit ihm die Mündung in diese Richtung (Bogenmaß, 0 = nach vorn).
func _point(turned: float) -> void:
	_muzzle.position = _spot(data["ranged"]["at"]).rotated(Vector3.UP, turned)
	_muzzle.rotation.y = turned + PI  # vorn am Haus ist +Z
	if _barrel != null:
		_barrel.rotation.y = turned


## Ein fertiges Tor geht auf, wenn jemand vom eigenen Volk kommt, und hinter dem Letzten wieder zu. Das ist nur fürs Auge: Wer durchdarf, regelt
## die Kollision, so klemmt auch niemand zwischen den Flügeln.
## Gibt zurück, ob es dabei an seiner Karte (way) gerechnet hat. waits: Das tut in diesem Bild schon ein anderes Tor.
func tick_gate(delta: float, waits: bool = false) -> bool:
	if _passage == null or village == null or not is_finished():
		return false
	_map_age += delta
	var draws: bool = _map != null and not _map.is_grown() and not waits
	if draws:
		_map.grow(MAP_STEP)
	_stay_left -= delta
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = GATE_LOOK_SECONDS * randf_range(0.8, 1.2)  # viele Tore sehen nicht alle im selben Bild nach
		if _is_awaited():
			if _stay_left <= 0.0:
				Sounds.at("gate", global_position)
			_stay_left = GATE_STAY_SECONDS
	var goal: float = float(_stay_left > 0.0)
	if _open == goal:
		return draws
	if _open == 1.0:
		Sounds.at("gate", global_position)
	_open = move_toward(_open, goal, delta / GATE_SWING_SECONDS)
	for i: int in _leaves.size():
		_leaves[i].rotation_degrees.y = 95.0 * smoothstep(0.0, 1.0, _open) * (1.0 if i == 0 else -1.0)
	return draws


## Kommt jemand vom eigenen Volk? Stehen Fremde davor, zählt er erst kurz vor dem Durchgang: Sonst schlügen sie vor einem offenen Tor in die Luft.
func _is_awaited() -> bool:
	var door: Vector3 = global_position + Vector3.DOWN * size.y / 2.0
	var near: float = INF
	for one: Node3D in Combat.targets_of([village], false):
		near = minf(near, one.global_position.distance_to(door) - (2.0 if one is Player else 0.0))  # ihre Kamera hängt weit hinter ihr
	return near < 1.5 or (near < 3.0 and Combat.nearest(Combat.targets_of(village.enemies, false), door, 6.0) == null)


## Das eigene Tor, über das man am kürzesten von from nach to kommt; null = keins in der Nähe.
static func gate_between(buildings: Array[Node3D], from: Vector3, to: Vector3) -> Building:
	var best: Building = null
	var best_way: float = GATE_REACH
	for node: Node3D in buildings:
		var gate := node as Building
		var way_long: float = gate.position.distance_to(from) + gate.position.distance_to(to)
		if gate._passage != null and gate.is_finished() and way_long < best_way:
			best_way = way_long
			best = gate
	return best


## Weg für das eigene Volk, wo die kurze Suche keinen findet, z. B. um eine Mauer herum und durch dieses Tor: von start bis auf arrive an goal
## heran oder wenigstens dicht daneben. Leer = es gibt keinen. null = die Karte der Gegend wächst noch, gleich noch einmal fragen.
func way(start: Vector3i, goal: AABB, arrive: float, is_solid: Callable, blocked: Dictionary) -> Variant:
	if _map != null:
		var path: Array[Vector3i] = _map.way_between(start, goal, arrive, blocked)
		var whole: bool = not path.is_empty() and Pathfinder.is_arrived(path[-1], goal, arrive)
		var free: bool = _map.is_free(path, blocked)
		if whole and free:
			return path
		if not _map.is_grown():
			return null
		if free and _map_age < MAP_SECONDS:
			return path
	_map = Pathfinder.map_around(Vector3i(_lane[0].x, origin.y, _lane[0].y), is_solid, blocked)
	_map_age = 0.0
	return null


## Baufortschritt nach seconds Arbeit; mehrere Arbeiter rufen das jeder für sich auf.
static func progress_after(current: float, seconds: float, time_needed: float) -> float:
	if time_needed <= 0.0:
		return 1.0
	return minf(1.0, current + seconds / time_needed)


## So viele Sekunden Arbeit von einem: Eine Baustelle wächst, ein beschädigtes Haus wird repariert. Bezahlt wird das vorher, für alles, was
## in diesem Augenblick fehlt; neuer Schaden kostet neu.
func add_work(seconds: float) -> void:
	if not needs_work():  # auch: abgebrochen oder zerstört, aber bis zum Ende des Bildes noch da
		return
	if is_finished():
		if _paid <= 0.0:
			village.pay(repair_cost(), null)
			_paid = max_health - health
		var step: float = minf(seconds * float(_repair_rule()["health_per_second"]), _paid)
		_paid -= step
		heal(step)
		Sounds.at("build", global_position, self)
		return
	progress = progress_after(progress, seconds, build_time())
	_show_progress()
	if is_finished():
		finished.emit()
	else:
		Sounds.at("build", global_position, self)


## Nächstes Gebäude, das der Strahl innerhalb von max_distance trifft, sonst null.
static func pick(candidates: Array[Node3D], from: Vector3, direction: Vector3, max_distance: float) -> Building:
	var best: Building = null
	var best_distance: float = max_distance
	for node: Node3D in candidates:
		var building := node as Building
		if building == null:
			continue
		var hit: Variant = building.get_aim_aabb().intersects_ray(from, direction)
		if hit != null and from.distance_to(hit) <= best_distance:
			best_distance = from.distance_to(hit)
			best = building
	return best


## Stelle am Haus aus buildings.json (Blöcke ab Mitte der Grundfläche), für alles, was an ihm hängt.
func _spot(at: Array) -> Vector3:
	return Vector3(at[0], at[1] - size.y / 2.0, at[2])


func get_aabb() -> AABB:
	return AABB(Vector3(origin), Vector3(size))


## Kasten zum Zielen: so hoch wie das, was man sieht (ein Modell kann höher sein als "size").
func get_aim_aabb() -> AABB:
	return AABB(Vector3(origin), Vector3(size.x, _top, size.z))


## Woraus der Kasten zum Zielen gerade besteht: bei "solid" nur aus den festen Teilen. Von einem offenen Tor bleiben Pfeiler und Sturz,
## dazwischen kann man hindurchschießen.
func get_aim_parts() -> Array[AABB]:
	if portal != null:  # der Ring in der Mitte samt seinem Licht: Es ist zu treffen, obwohl man hindurchgehen kann, und wer davorsteht, trifft frei
		return [transform * AABB(Vector3(-size_of(data).x / 2.0, -size.y / 2.0, -Portal.RING_DEPTH / 2.0), Vector3(size_of(data).x, _top, Portal.RING_DEPTH))]
	if not _solid.is_empty():
		return _solid
	var parts: Array[AABB] = []
	for shape: CollisionShape3D in _frame if _open > 0.5 else []:
		var part: AABB = transform * shape.transform * AABB(-shape.shape.size / 2.0, shape.shape.size)
		parts.append(part.merge(AABB(part.position, Vector3(part.size.x, origin.y + _top - part.position.y, part.size.z))))
	return [get_aim_aabb()] if parts.is_empty() else parts


## Spalten (x, z), in denen ein Gebäude steht -> Vector2i(unterste Höhe, oberste Höhe + 1). Für die Wegsuche.
## people: wer dort läuft. Für ihn sind die eigenen fertigen Tore offen.
static func blocked_columns(buildings: Array[Node3D], people: Village = null) -> Dictionary:
	var columns: Dictionary = {}
	for node: Node3D in buildings:
		var building := node as Building
		for x: int in building.size.x:
			for z: int in building.size.z:
				columns[Vector2i(building.origin.x + x, building.origin.z + z)] = Vector2i(building.origin.y, building.origin.y + building.size.y)
		if people != null and building.village == people and building.is_finished():
			for column: Vector2i in building._lane:
				columns[column] = Vector2i(building.origin.y + PASSAGE_HEIGHT, building.origin.y + building.size.y)
		for gap: Vector2i in building._gaps:
			columns.erase(gap)
	return columns


## Ein Punkt im Grundriss eines Gebäudes ist für Einheiten unerreichbar: stattdessen der nächste Punkt vor einer Wand.
static func beside(point: Vector3, buildings: Array[Node3D]) -> Vector3:
	for node: Node3D in buildings:
		var box: AABB = (node as Building).get_aabb()
		if point.x <= box.position.x or point.x >= box.end.x or point.z <= box.position.z or point.z >= box.end.z:
			continue
		var out: Array[Vector3] = [Vector3(box.position.x - 0.5, point.y, point.z), Vector3(box.end.x + 0.5, point.y, point.z),
			Vector3(point.x, point.y, box.position.z - 0.5), Vector3(point.x, point.y, box.end.z + 0.5)]
		out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(point) < b.distance_to(point))
		return out[0]
	return point


## Nur fertige Gebäude nehmen Rohstoffe an.
func is_dropoff() -> bool:
	return bool(data.get("dropoff", false)) and is_finished()


## Setzt die Teile aus "model" zusammen. null, wenn nichts genannt ist oder ein Teil fehlt.
static func build_model(parts: Array) -> Node3D:
	if parts.is_empty():
		return null
	var model := Node3D.new()
	for part: Variant in parts:
		var piece: Node3D = Models.open(PART_DIR + (String(part.get("part", "")) if part is Dictionary else "") + ".glb")
		if piece == null:
			model.free()
			return null
		var at: Array = part.get("at", [0, 0, 0])
		piece.position = Vector3(at[0], at[1], at[2])
		var scale_by: Variant = part.get("scale", 1.0)
		piece.scale = Vector3(scale_by[0], scale_by[1], scale_by[2]) if scale_by is Array else Vector3.ONE * float(scale_by)
		piece.rotation_degrees.y = float(part.get("turn", 0.0))
		model.add_child(piece)
	return model


## Laterne oder Feuer: 0 = aus, 1 = ganz hell. Eine Baustelle bleibt dunkel.
func shine(part: float) -> void:
	if _light != null:
		_light.visible = part > 0.0 and is_finished()
		_light.light_energy = data["light"]["energy"] * part


func _show_smoke(shown: bool) -> void:
	if _smoke != null and _smoke.emitting != shown:
		_smoke.emitting = shown


func _show_progress() -> void:
	_show_smoke(is_finished() and not data.has("recipe"))
	if _passage != null:  # die Baustelle ist für alle zu
		($Collision as CollisionShape3D).disabled = is_finished()
		for shape: CollisionShape3D in _frame:
			shape.disabled = not is_finished()
		_passage.collision_layer = 0 if not is_finished() else FOE_GATE if village != null and village.is_foe else OWN_GATE
	if _model != null:
		var half: Vector3 = Vector3(size_of(data)) / 2.0
		Models.show_site(_model, Vector3(half.x, maxf(progress * _top, SITE_START), half.z), is_finished())
		if _badge != null:
			_badge.visible = is_finished()  # vorher schwebte es über der Baustelle
		if portal != null:
			portal.refresh()
		return
	var mesh: MeshInstance3D = $Mesh
	_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if is_finished() else BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color.a = 1.0 if is_finished() else SITE_ALPHA
	mesh.scale.y = maxf(progress, 0.05)
	mesh.position.y = -size.y * (1.0 - mesh.scale.y) / 2.0  # wächst vom Boden nach oben


## Spalten (x, z) im Ring direkt um die Grundfläche, ohne Ecken; Seite für Seite, zuerst die in +x-Richtung.
static func ring_cells(corner: Vector3i, building_size: Vector3i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for z: int in building_size.z:
		cells.append(Vector2i(corner.x + building_size.x, corner.z + z))
	for x: int in building_size.x:
		cells.append(Vector2i(corner.x + x, corner.z + building_size.z))
	for z: int in building_size.z:
		cells.append(Vector2i(corner.x - 1, corner.z + z))
	for x: int in building_size.x:
		cells.append(Vector2i(corner.x + x, corner.z - 1))
	return cells


## Freie Stehplätze im Ring um das Gebäude, gap Blöcke von der Wand: Boden darunter, 2 Blöcke Luft, in keinem anderen Gebäude, keine Einheit dort.
## people: ein Dorf, das alle kennt, die dort im Weg sein können. Ein Lager gehört keinem.
func free_spots(world: WorldAccess, gap: int = 0, people: Village = village) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for cell: Vector2i in ring_cells(origin - Vector3i(gap, 0, gap), size + Vector3i(gap, 0, gap) * 2):
		var y: int = world.ground_y(cell.x, cell.y, origin.y + 8, 24)
		if y < -999 or world.is_solid(Vector3i(cell.x, y, cell.y)) or world.is_solid(Vector3i(cell.x, y + 1, cell.y)):
			continue
		var space := AABB(Vector3(cell.x, y, cell.y), Vector3(1, 2, 1))
		if people.all_buildings().any(func(other: Building) -> bool: return other.get_aabb().intersects(space)):
			continue
		if people.all_units().any(func(unit: Villager) -> bool: return unit.get_body_aabb().intersects(space)):
			continue
		result.append(Vector3(cell.x + 0.5, y, cell.y + 0.5))
	return result


## Blöcke in x, y und z. Nach einer oder drei Vierteldrehungen sind Breite und Tiefe vertauscht.
static func size_of(building_data: Dictionary, quarter_turns: int = 0) -> Vector3i:
	var s: Array = building_data.get("size", [1, 1, 1])
	return Vector3i(int(s[2]), int(s[1]), int(s[0])) if quarter_turns % 2 == 1 else Vector3i(int(s[0]), int(s[1]), int(s[2]))
