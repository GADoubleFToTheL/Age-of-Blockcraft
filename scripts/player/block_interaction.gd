class_name BlockInteraction
extends Node
## Abbauen (Maustaste halten, Dauer nach Härte) und Platzieren (Rechtsklick, Block aus der Schnellleiste)
## per Zielstrahl durch das Fadenkreuz. Das Werkzeug in der Hand zählt: die passende Art (blocks.json "tool")
## baut schneller ab, und Blöcke mit "tool_level" geben nur mit einem Werkzeug ab dieser Stufe etwas her.
## Jeder abgebaute Block und jeder Schlag nutzt das Stück in der Hand ab, bis es zerbricht. Zielt man auf eine Baustelle, baut Halten sie stattdessen auf;
## zielt man aus der Nähe auf einen Feind (Einheit oder Gebäude), schlägt Halten zu.
## Schläge laden sich auf: erst nach attack_cooldown Sekunden Pause trifft ein Schlag voll. Halten schlägt immer
## mit voller Kraft; wer schneller klickt, schlägt öfter, aber schwächer (attack_strength).
## Mit einer Schusswaffe in der Hand ("ranged" in items.json) schießt die Taste immer, statt abzubauen oder zu schlagen:
## je Schuss ein Stück Munition aus dem Inventar; "automatic" = Dauerfeuer, sonst je Druck ein Schuss.
## Angepasst aus Zylann/voxelgame (MIT), siehe CREDITS.md.

signal mining_progress_changed(progress: float)  ## 0.0 … 1.0
signal hint(text: String)
signal usable_building_changed(building: Building)  ## null = kein benutzbares Gebäude mehr im Fadenkreuz
signal attack_charge_changed(charge: float)  ## 0.0 (gerade zugeschlagen) … 1.0 (volle Kraft)

const NO_CELL: Vector3i = Vector3i(0, -100000, 0)
const NEEDS_FLOOR: String = "%s braucht festen Boden unter sich"  ## Fackel oder Laterne an einer Hauswand oder auf Laub
const QUIET: float = 0.7  ## so lange heißt es nicht „geht nicht“, nachdem das Wasser nachlief: Die Maustaste ist nur noch nicht losgelassen
const SLIDE: int = 3  ## so viele Blöcke rutscht eine Fackel an der Wand hinunter, auf die man zeigt
const DRAW: float = 0.35  ## nach diesem Teil der Pause zwischen zwei Schüssen spannt die Figur den Bogen neu
const MUZZLE := Vector3(0.22, -0.2, -0.6)  ## Mündung der Waffe, vom Kopf aus gesehen
const CRACKS_STAY: float = 0.15  ## so viele Sekunden bleiben die Risse nach dem letzten Schlag: Das Gelände zeigt einen Block etwas länger, als es ihn gibt
const CRACKS_FROM: float = 0.1  ## ab so viel Fortschritt reißt ein Block, vorher gehören sie noch dem vorigen
const CRACKS: Texture2D = preload("res://assets/effects/cracks.png")  ## Risse im Stein; malt tools/malen/risse.py
const CRUMBS: Texture2D = preload("res://assets/effects/crumbs.png")  ## ein Loch voller Krümel
const BREAKS: Dictionary[String, Texture2D] = {"wood": preload("res://assets/effects/notch.png"), "earth": CRUMBS, "sand": CRUMBS, "snow": CRUMBS,
	"leaves": CRUMBS}  ## so bricht ein Block auf, je nach Material ("sound" in blocks.json); alles andere reißt wie Stein
const CORNER: float = 0.22  ## so lang sind die Winkel um den angezielten Block, als Teil seiner Kante

var reach: float = 10.0  ## Reichweite ab dem Kopf der Figur
var attack_damage: float = 2.0  ## Schaden ohne Waffe (player.json); Schwert und Schärfe kommen über die Ausrüstung dazu
var attack_cooldown: float = 0.6  ## Sekunden Pause, bis ein Schlag wieder voll trifft
var attack_min_strength: float = 0.1  ## Anteil des Schadens bei einem Schlag direkt nach dem letzten
var attack_reach: float = 3.0  ## so nah muss der Feind sein
var no_harvest_speed: float = 0.3  ## Abbau-Tempo-Faktor, wenn der Block mit diesem Werkzeug nichts hergibt
var usable_building: Building  ## fertiges Gebäude mit Fenster ("opens" in buildings.json) im Fadenkreuz, sonst null
var _usable_id: int = 0  ## seine Kennung (0 = keins): Ein zerstörtes Gebäude sieht für Godot aus wie „keins“

var world: WorldAccess  ## setzt die Figur: abgebaut wird darüber, damit der Wald es mitbekommt
var _terrain_tool: VoxelTool
var _library: VoxelBlockyLibrary
var _blocks: Dictionary
var _items: Dictionary
var _inventory: Inventory
var _mining_speed: float = 1.0
var _mining_target: Vector3i
var _mining_slot: int = -1  ## Feld der Schnellleiste, mit dem der Block angefangen wurde
var _mining_progress: float = 0.0
## Abbauen gesperrt, bis die Taste losgelassen wird: nach dem Einfangen der Maus (der Klick soll nichts abbauen)
## und nach einem Block ohne Härte (sonst gräbt Halten einen Tunnel im Bildtakt).
var _mine_locked: bool = false
var _building_hold: bool = false  ## dieses Halten baut eine Baustelle oder kämpft: danach erst loslassen, bevor abgebaut wird
var _charge: float = 1000.0  ## Sekunden seit dem letzten Schlag oder Schuss (am Anfang längst aufgeladen)
var _shown_charge: float = 1.0
var _trigger_used: bool = false  ## bei diesem Halten ist schon ein Schuss gefallen
var _refused: bool = false  ## bei diesem Halten hieß es schon „geht nicht“
var _since_flood: float = QUIET  ## Sekunden, seit hier Wasser nachlief, siehe QUIET
var _lucky: bool = false  ## Glück-Wurf für den Block, der gerade abgebaut wird
var _cursor: MeshInstance3D
var _cracks: MeshInstance3D  ## Risse auf dem Block, sie wachsen mit dem Abbau …
var _cracks_left: float = 0.0  ## … und bleiben so viele Sekunden, siehe CRACKS_STAY
var _village: Village

@onready var _player: Player = get_parent()
@onready var _head: Node3D = get_parent().get_node("Head")
@onready var _camera: Camera3D = get_parent().get_node("Head/ShoulderArm/SpringArm3D/Camera3D")


func setup(terrain: VoxelTerrain, library: VoxelBlockyLibrary, blocks: Dictionary, items: Dictionary,
		inventory: Inventory, mining_speed: float, village: Village) -> void:
	_village = village
	_terrain_tool = terrain.get_voxel_tool()
	_terrain_tool.channel = VoxelBuffer.CHANNEL_TYPE
	_library = library
	_blocks = blocks
	_items = items
	_inventory = inventory
	_mining_speed = mining_speed
	_cursor = MeshInstance3D.new()
	_cursor.mesh = _create_aim_mesh()
	var aim := ShaderMaterial.new()
	aim.shader = load("res://assets/effects/aim.gdshader")
	_cursor.material_override = aim
	_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor.visible = false
	terrain.add_child(_cursor)
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/effects/cracks.gdshader")
	_cracks = MeshInstance3D.new()
	_cracks.mesh = BoxMesh.new()
	_cracks.material_override = look
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cracks.visible = false
	terrain.add_child(_cracks)


## true, wenn ein Block an dieser Stelle den Körper der Figur überlappen würde.
static func block_overlaps_body(block_position: Vector3i, body: AABB) -> bool:
	return AABB(Vector3(block_position), Vector3.ONE).intersects(body)


## Abbaudauer in Sekunden: Härte ÷ Abbau-Tempo. Härte 0 = sofort.
static func mining_time(hardness: float, mining_speed: float) -> float:
	if hardness <= 0.0:
		return 0.0
	return hardness / maxf(mining_speed, 0.001)


## Wie stark ein Schlag trifft, wenn der letzte charge Sekunden her ist: 1 = voll (ab cooldown Sekunden),
## direkt danach nur min_strength. Dazwischen steigt die Kraft erst langsam, dann schnell.
static func attack_strength(charge: float, cooldown: float, min_strength: float) -> float:
	var loaded: float = 1.0 if cooldown <= 0.0 else clampf(charge / cooldown, 0.0, 1.0)
	return lerpf(min_strength, 1.0, loaded * loaded)


## true, wenn der Drop ins Inventar passt (kein Drop passt immer).
static func has_room_for_drop(inventory: Inventory, drop: Dictionary) -> bool:
	return drop.is_empty() or inventory.free_space_for(drop["item"]) >= int(drop["amount"])


## Glück: Mit der Wahrscheinlichkeit luck (0 … 1) gibt es die doppelte Menge; roll ist eine Zufallszahl 0 … 1.
static func drop_amount(amount: int, luck: float, roll: float) -> int:
	return amount * 2 if roll < luck else amount


## Was ein Block beim Abbauen fallen lässt: {} oder {"item": ..., "amount": ...}.
static func get_drop(block_data: Dictionary) -> Dictionary:
	var drop: Variant = block_data.get("drop")
	if drop is Dictionary and not String(drop.get("item", "")).is_empty() and int(drop.get("amount", 0)) > 0:
		return {"item": String(drop["item"]), "amount": int(drop["amount"])}
	return {}


func _process(delta: float) -> void:
	if _terrain_tool == null:
		return
	_since_flood += delta
	_cracks_left -= delta
	_cracks.visible = _cracks_left > 0.0
	var aiming: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _player.is_building()
	var hit: VoxelRaycastResult = pointed_voxel(-1.0, true) if aiming else null  # ohne gefangene Maus (Karte, Inventar) kein Zielwürfel
	var thing: Node3D = pointed_thing(hit) if aiming else null
	var aimed: Building = thing as Building if thing is Building and (thing as Building).village == _village else null
	var foe: Node3D = thing if thing != null and aimed == null and _in_attack_reach(thing) else null
	var site: Building = aimed if aimed != null and not aimed.is_finished() else null
	var usable: Building = aimed if aimed != null and aimed.is_finished() and aimed.data.has("opens") else null
	_set_usable(usable)
	_cursor.visible = hit != null and thing == null
	var charged: float = _charge
	_charge += delta
	var gun: Dictionary = Equipment.ranged_of(_inventory.get_selected(), _items)
	var pause: float = _stat("attack_cooldown", attack_cooldown)
	if not gun.is_empty():
		gun = gun.duplicate()
		gun["cooldown"] = _stat("ranged_cooldown", float(gun.get("cooldown", 0.5)))
		if charged < gun["cooldown"] * DRAW and _charge >= gun["cooldown"] * DRAW:
			var draw: String = gun.get("draw", "")
			Sounds.ui(draw)
	_show_charge(pause if gun.is_empty() else gun["cooldown"])
	if hit != null:
		var box: AABB = _frame_of(hit.position)
		_cracks.scale = box.size * 1.004  # knapp über der Oberfläche des Blocks
		_cursor.transform = Transform3D(Basis.from_scale(box.size), Vector3(hit.position) + box.position)

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _player.is_building():
		_mine_locked = true
	elif not Input.is_action_pressed("mine"):
		_mine_locked = false
		_refused = false
		_since_flood = QUIET  # ein neuer Klick bekommt gleich seine Antwort
		_building_hold = false
		_trigger_used = false
	if _mine_locked or not Input.is_action_pressed("mine"):
		_set_progress(0.0)
		return
	if not gun.is_empty():
		_building_hold = true  # Wechsel auf ein Werkzeug bei gedrückter Taste: erst loslassen, dann abbauen
		_mining_target = NO_CELL
		_set_progress(0.0)
		_shoot(gun)
		return
	if foe != null:
		_building_hold = true
		_mining_target = NO_CELL
		_set_progress(0.0)
		if _charge >= pause or Input.is_action_just_pressed("mine"):  # Halten wartet auf volle Kraft, ein neuer Klick nicht
			var held: Dictionary = _items.get(_inventory.get_selected().get("item", ""), {}).get("equipment", {})
			var armed: bool = held.get("slot") == "weapon"
			Sounds.ui("strike" if armed else "punch")
			_player.swing()
			var strength: float = attack_strength(_charge, pause, attack_min_strength)
			foe.call("take_damage", _stat("damage", attack_damage), _player, strength)
			if held.has("model"):
				_player.slash()
			_player.abilities.gain(_stat("energy_on_hit", 0.0) * strength)
			_charge = 0.0
			_show_charge(pause)
			_wear_held()
		return
	_player.swing()  # Abbauen, Bauen oder ins Leere: im gleichen Takt, solange die Taste gedrückt ist
	if site != null:
		_building_hold = true
		site.add_work(delta * _stat("build_speed", 1.0))
		_mining_target = NO_CELL  # angefangener Block zählt danach nicht weiter
		_set_progress(site.progress)
		if site.is_finished():
			_mine_locked = true  # sonst baut weiter Halten gleich den Boden darunter ab
			_set_progress(0.0)
		return
	if _building_hold:  # Baustelle ist fertig (auch durch Dorfbewohner) oder nicht mehr im Blick: erst loslassen
		_mine_locked = true
		_set_progress(0.0)
		return
	if hit == null or thing != null:  # ein Gebäude oder Feind verdeckt den Block dahinter
		Sounds.ui("swing")
		_set_progress(0.0)
		return
	if hit.position != _mining_target or _inventory.selected != _mining_slot:
		_mining_target = hit.position
		_mining_slot = _inventory.selected  # anderes Werkzeug gewählt: der Block fängt von vorn an
		_set_progress(0.0)
	_mine_step(hit.position, delta)


## Meldet die Aufladung (0 … 1), wenn sie sich ändert – auch nach einem Wechsel zwischen Waffen mit verschiedener Pause.
func _show_charge(cooldown: float) -> void:
	var charge: float = 1.0 if cooldown <= 0.0 else clampf(_charge / cooldown, 0.0, 1.0)
	if charge != _shown_charge:
		_shown_charge = charge
		attack_charge_changed.emit(charge)


## Darf jetzt ein Schuss fallen? charge: Sekunden seit dem letzten; used: bei diesem Halten fiel schon einer.
static func can_shoot(gun: Dictionary, charge: float, used: bool) -> bool:
	return charge >= float(gun.get("cooldown", 0.5)) and (not used or bool(gun.get("automatic", false)))


## Ein Schuss aus der Waffe in der Hand, wenn sie bereit ist und Munition im Inventar liegt.
func _shoot(gun: Dictionary) -> void:
	if not can_shoot(gun, _charge, _trigger_used):
		return
	_trigger_used = true
	var ammo: String = String(gun.get("ammo", ""))
	if not ammo.is_empty() and _inventory.count(ammo) <= 0:
		Sounds.ui("no_ammo")
		if not _player.untargetable:  # gleich nach dem Tod steht dort, warum die Munition weg ist
			hint.emit(GameData.say("Keine Munition im Inventar: %s") % String(_items.get(ammo, {}).get("name", ammo)))
		_mine_locked = true  # einmal je Druck melden, sonst verdeckt Halten jeden anderen Hinweis
		return
	var shot: Dictionary = gun.duplicate()
	shot["energy_on_hit"] = _stat("energy_on_shot", 0.0)
	launch(shot, _stat("ranged_damage", _stat("damage", float(gun.get("damage", 1.0)))))
	_player.flash(float(gun.get("flash", 0.0)))
	_charge = 0.0
	_show_charge(float(gun.get("cooldown", 0.5)))
	if not ammo.is_empty() and randf() >= _stat("ammo_saved", 0.0):
		_inventory.remove_item(ammo, 1)
	_wear_held()


## Ein Geschoss durchs Fadenkreuz oder turn Grad seitlich daneben. gun: Werte der Waffe ("ranged" in items.json) oder einer
## Fähigkeit; damage ist schon fertig verrechnet.
func launch(gun: Dictionary, damage: float, turn: float = 0.0) -> void:
	var range_limit: float = float(gun.get("range", 60.0))
	var direction: Vector3 = spread((-_camera.global_basis.z).rotated(_camera.global_basis.y.normalized(), deg_to_rad(turn)),
		float(gun.get("spread_degrees", 0.0)), randf(), randf())
	var from: Vector3 = _sight_start()
	var hit: VoxelRaycastResult = world.raycast(from, direction, range_limit)
	var distance: float = range_limit if hit == null else hit.distance
	var foe: Node3D = Combat.pick(Combat.targets_of(_village.enemies), from, direction, distance)
	if foe != null:
		distance = Combat.ray_distance(foe, from, direction)
	var aim: Vector3 = from + direction * distance
	var muzzle: Vector3 = _head.global_transform * MUZZLE
	# Dicht vor einer Wand steckt die Mündung schon darin, an Ecken und Brüstungen stünde ein Block oder Gebäude in
	# ihrer Bahn, das im Fadenkreuz gar nicht zu sehen ist: dann startet der Schuss am Auge.
	var in_way: Node3D = Combat.pick(Combat.targets_of(_village.enemies) + _village.buildings, muzzle, muzzle.direction_to(aim), muzzle.distance_to(aim))
	if (in_way != null and in_way != foe) or not Combat.has_sight(world, _head.global_position, muzzle) or _head.global_position.distance_to(aim) < 1.5 \
			or not Combat.has_sight(world, muzzle, aim.move_toward(muzzle, 0.1)):
		muzzle = _head.global_position
	var shot: Arrow = Arrow.fire(_player.get_parent(), muzzle, aim, damage, gun, _player, world, _village)
	if muzzle == _head.global_position:
		shot.hidden = 3.0  # vom Auge aus läge er so lange groß auf dem Fadenkreuz


## Gedrückte Maustaste gilt erst nach dem Loslassen wieder (nach dem Tod der Figur).
func lock_until_release() -> void:
	_mine_locked = true


## Schussrichtung mit Streuung: höchstens degrees neben direction. a und b sind Zufallszahlen 0 … 1.
static func spread(direction: Vector3, degrees: float, a: float, b: float) -> Vector3:
	var side: Vector3 = direction.cross(Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT).normalized()
	return direction.rotated(side, deg_to_rad(degrees) * a).rotated(direction, TAU * b).normalized()


## Gibt dieser Block die doppelte Menge? Was jemand gebaut hat, nie: Setzen und Abbauen brächte sonst Blöcke aus dem Nichts.
func _is_lucky(position: Vector3i, amount: int, fits: bool) -> bool:
	return not world.by_hand.has(position) and not world.is_built(position) and drop_amount(amount, _player.stat("luck", 0.0, fits), randf()) > amount


func _mine_step(position: Vector3i, delta: float) -> void:
	var block: Dictionary = _blocks.get(_block_name_at(position), {})
	var problem: String = _dig_problem(position, block)
	if not problem.is_empty():
		if _since_flood >= QUIET:
			_refuse(problem)
		_set_progress(0.0)
		return
	var held: Dictionary = _inventory.get_selected()
	var fits: bool = Equipment.tool_fits(held, block, _items)  # falsches Werkzeug zählt wie die bloße Hand
	var yields: bool = Equipment.can_harvest(held, block, _items)
	var drop: Dictionary = get_drop(block) if yields else {}
	if not yields and _mining_progress == 0.0:
		hint.emit(_tool_problem(block))
	if _mining_progress == 0.0:  # einmal je Block würfeln
		_lucky = not drop.is_empty() and _is_lucky(position, drop["amount"], fits)
	if _lucky and not drop.is_empty():
		var doubled: Dictionary = {"item": drop["item"], "amount": drop["amount"] * 2}
		if has_room_for_drop(_inventory, doubled):
			drop = doubled  # passt das Doppelte nicht mehr, gibt es die einfache Menge statt „Inventar voll“
	var above: Vector3i = position + Vector3i.UP
	problem = "" if has_room_for_drop(_inventory, drop) else "Inventar voll"
	if problem.is_empty() and world.is_torch(above):
		problem = harvest_problem(above)
	if not problem.is_empty():
		_refuse(problem)
		_set_progress(0.0)
		return
	var duration: float = 0.0 if world.is_torch(position) else mining_time(float(block.get("hardness", 0.0)),
		_player.stat("mining_speed", _mining_speed, fits) * (1.0 if yields else no_harvest_speed))  # eine Fackel geht mit dem kürzesten Klick weg
	_set_progress(1.0 if duration <= 0.0 else _mining_progress + delta / duration)
	if _mining_progress >= CRACKS_FROM and not block.has("model") and not block.has("mesh"):  # Fackel und Gras sind mit einem Schlag weg, und die Risse hingen in der Luft
		_break_open(position, block, _mining_progress)
	if Sounds.ui(Sounds.of_block("hit", block)):  # nicht am Ort des Blocks: Neben zwanzig Leuten bei der Arbeit wäre kein Platz mehr dafür
		Effects.chips(_cursor.transform * AABB(Vector3.ZERO, Vector3.ONE), _head.global_position, block, 4 if fits else 2)
	if _mining_progress >= 1.0 and world.is_torch(above) and harvest(above):  # ohne Boden fiele sie um: Sie kommt zuerst mit, der Block im nächsten Bild
		world.remove(above)
	elif _mining_progress >= 1.0:
		world.remove(position)
		if world.is_water(position):
			_since_flood = 0.0  # jetzt zeigt man auf den Grund des Sees
		if _village != null:
			_village.count("block")
		if not drop.is_empty():
			_take(drop)
			_player.hero.gain("block", float(block.get("hardness", 0.0)))
			_player.abilities.gain(_stat("energy_on_block", 0.0) * float(block.get("hardness", 0.0)))
		_set_progress(0.0)
		_mine_locked = duration <= 0.0
		if duration > 0.0 and not block.has("mesh"):  # an einem Grasbüschel wird keine Hacke stumpf
			_wear_held()


## Zeigt, wie weit der Block an dieser Stelle schon aufgebrochen ist. Darin kommt die Farbe dessen hervor, was er hergibt: unter Gras also Erde.
func _break_open(position: Vector3i, block: Dictionary, progress: float) -> void:
	var material: String = block.get("sound", "")
	var inside: Dictionary = Effects.WOOD if material == "wood" else _blocks.get(get_drop(block).get("item", ""), block)
	var look := _cracks.material_override as ShaderMaterial
	look.set_shader_parameter("picture", BREAKS.get(material, CRACKS))
	look.set_shader_parameter("tint", Color(inside.get("color", "#808080")))
	look.set_shader_parameter("progress", progress)
	_cracks.position = Vector3(position) + Vector3.ONE * 0.5
	_cracks.visible = true
	_cracks_left = CRACKS_STAY


## Geht nicht: Hinweis und Ton. Wer die Maustaste gedrückt hält, hört ihn nur einmal.
func _refuse(text: String) -> void:
	hint.emit(text)
	if not _refused:
		Sounds.ui("denied")
	_refused = Input.is_action_pressed("mine")


## Warum dieser Block stehen bleibt; "" = er darf weg.
func _dig_problem(cell: Vector3i, block: Dictionary) -> String:
	if world.flood_of(cell) != null:
		return _age_problem(block)
	return "Hier würde Wasser einbrechen: Die Grube ist zu groß oder zu tief" if cell.y == world.generator.water else "Hier würde Wasser einbrechen"


## Z. B. „Kupfererz: Ab Bronzezeit“; "" = in diesem Zeitalter abbaubar.
## Für die Figur zählt das Zeitalter und das Werkzeug in der Hand – die Werkzeug-Forschung nur für Dorfbewohner.
func _age_problem(block: Dictionary) -> String:
	var problem: String = "" if _village == null or _village.research == null else _village.research.mine_problem(block, false)
	return problem if problem.is_empty() else "%s: %s" % [String(block.get("name", "?")), problem]


func _tool_problem(block: Dictionary) -> String:
	return GameData.say("%s: gibt nur mit %s oder besser etwas her") % [String(block.get("name", "?")), Equipment.needed_tool_name(block, _items)]


func _take(drop: Dictionary) -> void:
	_inventory.add(drop["item"], drop["amount"])
	Sounds.ui("pickup")
	if _village != null and _village.research != null:
		_village.research.notice("item", drop["item"])  # Meilenstein, z. B. erster Feuerstein


func _set_usable(building: Building) -> void:
	var id: int = 0 if building == null else building.get_instance_id()
	if id != _usable_id:
		_usable_id = id
		usable_building = building
		usable_building_changed.emit(building)


## Warum eine Fähigkeit diesen Block nicht in den Rucksack holen kann; "" = es geht. Es gelten die Regeln fürs Abbauen von
## Hand, nur zählt jedes Werkzeug im Rucksack, nicht bloß das in der Hand.
func harvest_problem(cell: Vector3i) -> String:
	var block: Dictionary = world.blocks.get(world.block_at(cell), {})
	var problem: String = _dig_problem(cell, block)
	if not problem.is_empty():
		return problem
	if not range(_inventory.size()).any(func(i: int) -> bool: return Equipment.can_harvest(_inventory.get_slot(i), block, _items)):
		return _tool_problem(block)
	return "" if has_room_for_drop(_inventory, get_drop(block)) else "Inventar voll"


## Holt den Block in den Rucksack ("take" einer Explosion); true = er darf aus der Welt verschwinden. Gibt keine Erfahrung.
## Eine Fackel darauf fiele ohne ihn um. Sie kommt zuerst mit; passt sie nicht hinein, bleibt beides stehen.
func harvest(cell: Vector3i) -> bool:
	var above: Vector3i = cell + Vector3i.UP
	if world.is_torch(above) and harvest_problem(cell).is_empty() and harvest(above):
		world.remove(above)
	if world.is_torch(above) or not harvest_problem(cell).is_empty():
		return false
	var drop: Dictionary = get_drop(world.blocks.get(world.block_at(cell), {}))
	if not drop.is_empty():
		_take(drop)
	if _village != null:
		_village.count("block")
	return true


func _unhandled_input(event: InputEvent) -> void:
	if _terrain_tool != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("place"):
		_place_selected()


func _place_selected() -> void:
	var slot: Dictionary = _inventory.get_selected()
	if slot.is_empty() or _player.is_building():
		Sounds.ui("denied")
		return
	var block_name: String = _items.get(slot["item"], {}).get("places_block", "")
	var block_id: int = _library.get_model_index_from_resource_name(block_name) if not block_name.is_empty() else -1
	if block_id < 0:
		_refuse("Das lässt sich nicht platzieren")
		return
	var hit: VoxelRaycastResult = pointed_voxel(-1.0, true)
	var solid: bool = _blocks[block_name].get("solid", true)
	var cell: Vector3i = NO_CELL if hit == null else hit.position if world.is_flora(hit.position) else hit.previous_position  # auf Gras gesetzt, ersetzt er es
	if pointed_thing(hit) is Building:
		_refuse("Hier steht schon etwas" if solid else GameData.say(NEEDS_FLOOR) % _items[slot["item"]]["name"])
		return
	if hit == null or pointed_thing(hit) != null or world.is_torch(hit.position) or world.is_torch(cell) \
			or (solid and block_overlaps_body(cell, _player.get_body_aabb())):
		Sounds.ui("denied")
		return  # nichts im Blick, ein Feind oder eine Fackel steht davor, oder die Figur steht selbst dort
	if not solid:
		var foot: Variant = foot_below(cell, world, _items)
		if foot == null:
			_refuse(GameData.say(NEEDS_FLOOR) % _items[slot["item"]]["name"])
			return
		cell = foot
		if world.is_water(cell):
			_refuse("Im Wasser geht das Licht aus")
			return
	if world.is_torch(cell) or _village.all_buildings().any(func(building: Building) -> bool: return building.get_aabb().has_point(Vector3(cell) + Vector3.ONE * 0.5)):
		_refuse("Hier steht schon etwas")  # Fackel vom Hang in das Haus davor gerutscht oder Block in den Durchgang eines Tors
		return
	if solid and _village.all_units().any(func(unit: Villager) -> bool: return block_overlaps_body(cell, unit.get_body_aabb().grow(-0.01))):
		_refuse("Jemand steht im Weg")  # egal, wem er gehört: Er klemmte im Block fest und fiele mit dem nächsten durch die Welt. Unter den Füßen ist Platz (-0.01: sie schwanken)
		return
	world.place(cell, block_name)
	_player.swing()
	_inventory.remove_from_slot(_inventory.selected)


## Wo eine Fackel stehen bleibt: hier oder bis zu SLIDE Blöcke darunter auf dem ersten festen Block (vielleicht steht dort schon eine).
## null = nirgends, auch nicht auf Laub.
static func foot_below(cell: Vector3i, in_world: WorldAccess, items: Dictionary) -> Variant:
	for i: int in SLIDE + 1:
		var below: Vector3i = cell + Vector3i.DOWN
		if in_world.is_solid(below):
			return null if BuildMode.is_wild_plant(in_world.block_at(below), in_world.blocks, items) else cell
		cell = below
	return null


## Das Stück in der Hand hat einmal gearbeitet; zerbricht es, kommt eine Meldung
## und es geht erst nach dem Loslassen weiter (sonst gräbt Halten unbemerkt mit der bloßen Hand weiter).
func _wear_held() -> void:
	if randf() > _stat("wear", 1.0):
		return
	var held_name: String = String(_items.get(_inventory.get_selected().get("item", ""), {}).get("name", "?"))
	if _inventory.wear_selected():
		Sounds.ui("tool_broken")
		hint.emit(GameData.say("%s ist zerbrochen") % held_name)
		_mine_locked = true


## Grundwert der Figur, mit Forschung und Ausrüstung verrechnet (wirkt sofort).
func _stat(stat_name: String, base: float) -> float:
	return _player.stat(stat_name, base)


## So groß ist der Rahmen um einen Block: bei einer Fackel schmal, und um das Laub geht er außen herum. Es steht über den Würfel hinaus und verdeckte ihn.
func _frame_of(position: Vector3i) -> AABB:
	var box: AABB = _library.get_model(_terrain_tool.get_voxel(position)).collision_aabbs[0]
	return box.grow(0.15) if BlockLibrary.has_twigs(_blocks.get(_block_name_at(position), {})) else box


func _block_name_at(position: Vector3i) -> String:
	var id: int = _terrain_tool.get_voxel(position)
	return _library.models[id].resource_name if id > 0 and id < _library.models.size() else ""


func _set_progress(value: float) -> void:
	if value != _mining_progress:
		_mining_progress = value
		mining_progress_changed.emit(minf(value, 1.0))


## Hier beginnt jeder Blick durchs Fadenkreuz. Von hinten gesehen erst auf Höhe der Figur: Gras und Gegner zwischen ihr und der Kamera stehen in ihrem Rücken.
func _sight_start() -> Vector3:
	var ahead: Vector3 = -_camera.global_basis.z
	return _camera.global_position + ahead * maxf(ahead.dot(_head.global_position - _camera.global_position), 0.0)


## Strahl in Blickrichtung der Kamera, damit er in 1st und 3rd Person genau durchs Fadenkreuz geht.
## Reichweite ab dem Kopf; ohne Angabe die normale Reichweite der Figur. torches: auch Fackeln und Pflanzen zählen, zum Abbauen und Setzen.
func pointed_voxel(distance: float = -1.0, torches: bool = false) -> VoxelRaycastResult:
	var from: Vector3 = _sight_start()
	var limit: float = (_stat("reach", reach) if distance < 0.0 else distance) + from.distance_to(_head.global_position)
	return _terrain_tool.raycast(from, -_camera.global_basis.z, limit) if torches else world.raycast(from, -_camera.global_basis.z, limit)


## Was im Fadenkreuz steht und näher ist als der anvisierte Block: eigenes Gebäude, Baustelle,
## etwas vom Feind (Einheit, Gebäude) oder das Lager eines Funds; sonst null. Hohes Gras deckt niemanden.
func pointed_thing(hit: VoxelRaycastResult) -> Node3D:
	if _village == null:
		return null
	if hit != null and world.is_flora(hit.position):
		hit = pointed_voxel()
	var from: Vector3 = _sight_start()
	var direction: Vector3 = -_camera.global_basis.z
	var max_distance: float = _stat("reach", reach) + from.distance_to(_head.global_position)
	if hit != null:
		var entry: Variant = AABB(Vector3(hit.position), Vector3.ONE).intersects_ray(from, direction)
		if entry != null:
			max_distance = minf(max_distance, maxf(from.distance_to(entry), hit.distance))  # eine Fackel füllt ihre Zelle nicht: Jemand kann vor ihr darin stehen
	return Combat.pick(_village.buildings + _village.landmarks + Combat.targets_of(_village.enemies), from, direction, max_distance)


## Feind im Fadenkreuz bis max_distance (weiter als die eigene Reichweite, für Befehle an Soldaten), sonst null.
func pointed_foe(max_distance: float) -> Node3D:
	var hit: VoxelRaycastResult = pointed_voxel(max_distance)
	var from: Vector3 = _sight_start()
	return Combat.pick(Combat.targets_of(_village.enemies), from, -_camera.global_basis.z,
		max_distance + from.distance_to(_head.global_position) if hit == null else hit.distance)


## Kann die Figur das mit der Hand treffen? Das Lager eines Funds gehört niemandem und geht nicht kaputt.
func _in_attack_reach(target: Node3D) -> bool:
	var from: Vector3 = _sight_start()
	return not target in _village.landmarks and Combat.ray_distance(target, from, -_camera.global_basis.z) <= attack_reach + from.distance_to(_head.global_position)


## Winkel an den acht Ecken des angezielten Blocks. Wie dick und welche Farbe, macht aim.gdshader.
static func _create_aim_mesh() -> ArrayMesh:
	var drawing := SurfaceTool.new()
	drawing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bright: float in [0.0, 1.0]:  # dunkler Rand und heller Strich
		for i: int in 8:
			var corner := Vector3(i & 1, i >> 1 & 1, i >> 2)
			for axis: int in 3:
				var along := Vector3.ZERO
				along[axis] = 1.0 - 2.0 * corner[axis]
				for place: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					drawing.set_color(Color(bright, 0.0, 0.0))
					drawing.set_normal(along)
					drawing.set_uv(place)
					drawing.add_vertex(corner + along * (CORNER if place.x > 0.0 else 0.0))
	return drawing.commit()
