class_name Abilities
extends RefCounted
## Die drei Fähigkeiten der Figur (Tasten Q, C, T): Energie, Wartezeiten und was beim Auslösen geschieht.
## Welche es gibt und wie stark sie sind, steht in data/classes.json ("ability"); Hero.ability verrechnet Stufe und
## Verbesserungen. Jede kostet "energy" und ist erst nach "cooldown" Sekunden wieder bereit.
## Arten ("kind"):
## "circle" – alle im Umkreis "radius" der Figur (0 = nur sie selbst): "heal" (Leben) und "own" (Werte für "seconds" Sekunden)
##   für sie und ihre Leute, "repair" für eigene Gebäude, "damage" und "foes" (Werte für "seconds" Sekunden) für Gegner.
## "shot" – Geschoss durchs Fadenkreuz mit "damage", "range" und "projectile_speed" (siehe Arrow), "count" Stück nebeneinander,
##   je "fan_degrees" auseinander. Mit "radius" platzt es (siehe Explosion).
## "blast" – der Block oder Gegner im Fadenkreuz explodiert.
## "leap" – Satz über "distance" Blöcke (siehe Player.leap).
## "rain" – Pfeilregen auf die Stelle im Fadenkreuz, höchstens "range" Blöcke weit weg (siehe ArrowRain).
## Blöcke aus einem Krater ("crater") landen im Rucksack, wenn die Figur sie auch von Hand bekäme; die anderen bleiben stehen.
## Energie und Wartezeiten stehen nicht im Spielstand: nach dem Laden ist alles bereit.

const GLOW_SECONDS: float = 0.8  ## so lange leuchtet auf, wen eine Fähigkeit trifft

var energy: float = 0.0
var max_energy: float = 0.0
var _player: Player
var _aim: BlockInteraction  ## Fadenkreuz und Rucksack der Figur
var _waits: Dictionary = {}  ## Feld im Klassenbaum -> [Sekunden, bis die Fähigkeit wieder bereit ist, ganze Wartezeit]


func setup(player: Player) -> void:
	_player = player
	player.hero.village = player.village
	_aim = player.get_node("BlockInteraction")
	refill()


## Alles bereit (am Anfang und nach dem Laden).
func refill() -> void:
	_waits.clear()
	max_energy = _player.stat("energy", _player.hero.base("energy"))
	energy = max_energy


func tick(delta: float) -> void:
	max_energy = _player.stat("energy", _player.hero.base("energy"))
	gain(_player.stat("energy_regen", _player.hero.base("energy_regen")) * delta)
	for id: String in _waits.keys():
		_waits[id][0] -= delta
		if _waits[id][0] <= 0.0:
			_waits.erase(id)


func gain(amount: float) -> void:
	energy = minf(energy + amount, max_energy)


## Sekunden, bis diese Fähigkeit wieder bereit ist.
func wait_left(id: String) -> float:
	return _waits[id][0] if _waits.has(id) else 0.0


## Dasselbe als Anteil der ganzen Wartezeit: 1 = gerade ausgelöst, 0 = bereit.
func wait_share(id: String) -> float:
	return _waits[id][0] / _waits[id][1] if _waits.has(id) else 0.0


## Löst die Fähigkeit auf dieser Taste aus (1 bis 3). Gibt zurück, warum es nicht geht; "" = ausgelöst, oder sie ist noch
## nicht wieder bereit (das zeigt ihr Feld neben der Schnellleiste).
func use(slot: int) -> String:
	var hero: Hero = _player.hero
	var id: String = hero.ability_on(slot)
	if id.is_empty():
		return ""
	if not hero.researched.has(id):
		return GameData.say("%s: erst im Klassenbaum lernen ({class_tree})") % String(hero.get_techs()[id].get("name", id))
	if wait_left(id) > 0.0:
		Sounds.ui("not_ready")
		return ""
	var ability: Dictionary = hero.ability(id)
	if energy < ability["energy"]:
		return "Zu wenig Energie"
	var problem: String = _start(id, ability)
	if problem.is_empty():
		energy -= ability["energy"]
		_waits[id] = [ability["cooldown"], ability["cooldown"]]
		Sounds.ui(String(ability.get("sound", "")))
		_player.swing()
	return problem


func _start(id: String, ability: Dictionary) -> String:
	match String(ability.get("kind", "")):
		"circle":
			_circle(id, ability)
			return ""
		"shot":
			_shot(ability)
			return ""
		"blast":
			return _blast(ability)
		"leap":
			_player.leap(ability["distance"])
			return ""
		"rain":
			return _rain(ability)
	return GameData.say("Unbekannte Art: %s") % ability.get("kind", "")


func _circle(id: String, ability: Dictionary) -> void:
	var village: Village = _player.village
	var radius: float = float(ability.get("radius", 0.0))
	var seconds: float = float(ability.get("seconds", 0.0))
	var damage: float = float(ability.get("damage", 0.0))
	var color := Color.html(String(ability.get("color", "#ffffff")))
	var helps: bool = ability.has("own") or float(ability.get("heal", 0.0)) > 0.0
	var friends: Array[Node3D] = [_player]
	friends.append_array(_near(village.units, radius))
	for friend: Node3D in friends:
		friend.call("heal", float(ability.get("heal", 0.0)))
		(friend.get("buffs") as Buffs).add(id, ability.get("own", []), seconds)
		if helps:
			friend.call("glow", color, GLOW_SECONDS)
	for building: Node3D in _near(village.buildings, radius):
		building.call("heal", float(ability.get("repair", 0.0)))
	for foe: Node3D in _near(Combat.targets_of(village.enemies), radius):
		if damage > 0.0:
			foe.call("take_damage", damage, _player)
		if foe is Villager:
			(foe as Villager).buffs.add(id, ability.get("foes", []), seconds)
			if damage > 0.0 or ability.has("foes"):
				(foe as Villager).glow(color, maxf(GLOW_SECONDS, seconds if ability.has("foes") else 0.0))
	AbilityRing.spread(_player.get_parent(), _player.global_position, maxf(radius, 1.5), color)


func _shot(ability: Dictionary) -> void:
	var shot: Dictionary = ability.duplicate()
	shot.erase("sound")  # der kommt einmal beim Auslösen, nicht je Geschoss
	if ability.has("radius"):
		shot["explosion"] = _explosion(ability)
	var count: int = roundi(float(ability.get("count", 1.0)))
	for i: int in count:  # auch bei einer geraden Zahl fliegt einer genau dorthin, wo man hinzielt
		_aim.launch(shot, ability["damage"], (i - floori(count / 2.0)) * float(ability.get("fan_degrees", 0.0)))


func _blast(ability: Dictionary) -> String:
	var hit: VoxelRaycastResult = _aim.pointed_voxel()
	var thing: Node3D = _aim.pointed_thing(hit)
	if (hit == null and thing == null) or (thing is Building and (thing as Building).village == _player.village):
		return "Kein Block in Reichweite"
	var problem: String = _aim.harvest_problem(hit.position) if thing == null else ""
	if thing == null and problem.is_empty() and (Explosion.carries_tree(hit.position, _aim.world.generator) \
			or Explosion.carries_building(hit.position, Explosion.building_boxes(_player.village))):
		problem = "Der Boden unter Gebäuden und Bäumen bleibt stehen"
	if problem.is_empty():
		var at: Vector3 = Vector3(hit.position) + Vector3.ONE * 0.5 if thing == null else thing.global_position
		Explosion.blast(at, ability["damage"], _explosion(ability), _player, _aim.world, _player.village)
	return problem


func _rain(ability: Dictionary) -> String:
	var foe: Node3D = _aim.pointed_foe(ability["range"])
	var hit: VoxelRaycastResult = _aim.pointed_voxel(ability["range"])
	if foe == null and hit == null:
		return "Zu weit weg"
	var at: Vector3
	if foe != null:
		at = foe.global_position
	else:  # auf dem Boden: unter dem Laub oder am Fuß der Wand, auf die man zielt
		var cell: Vector3i = hit.previous_position
		var ground: int = _aim.world.ground_y(cell.x, cell.z, cell.y)
		at = Vector3(cell.x + 0.5, cell.y if ground == -1000 else ground, cell.z + 0.5)
	ArrowRain.fall(_player.get_parent(), at, ability, _player, _aim.world)
	AbilityRing.spread(_player.get_parent(), at, ability["radius"], Color.html(String(ability["color"])))
	return ""


func _explosion(ability: Dictionary) -> Dictionary:
	var explosion: Dictionary = ability.duplicate()
	explosion["sound"] = ability.get("hit_sound", "explosion")
	explosion["take"] = _aim.harvest
	return explosion


## Wer von diesen steht im Umkreis der Figur? radius 0 = niemand.
func _near(targets: Array[Node3D], radius: float) -> Array[Node3D]:
	return Combat.around(targets, _player.get_body_aabb().get_center(), radius if radius > 0.0 else -1.0)
