class_name Pits
extends RefCounted
## Die Gruben der Sammler schließen sich wieder: Ist einer mit seiner Treppe fertig oder holt er länger etwas anderes, fällt ihr Eingang Block für
## Block zu, bis dort wieder Gras wächst. Sonst ist der Boden rund ums Dorf nach einer Stunde voller Löcher. Weiter unten bleibt sie hohl.
## Zurück kommt nur, was die Sammler selbst herausgeholt haben: Der Schacht des Spielers und die Treppe daneben bleiben, wie sie sind.
## Offen bleibt sie, solange jemand drin ist, und für immer, wenn darin eine Fackel steht oder die Figur etwas hingesetzt hat.
## Treppen, die der Spieler befohlen hat, gehören ihm: Sie stehen nicht in Village.pits.
## Einzelne Löcher (remember) stehen dort als Grube der Länge 1. Statt der Stufen steht da, wie tief es ist.

## Was Village.pits je Grube festhält: Anfang, Richtung, Stufen (danach ein Stollen), Länge, wann zuletzt jemand da war, welche Blöcke zurückkommen
enum {START, WAY, STAIRS, LAST, USED, DUG}

const LOOK_SECONDS: float = 0.25  ## so oft ist in jedem Dorf eine Grube dran. Fällt sie gerade zu, kommt jedes Mal ein Block dazu
const KEEP_SECONDS: float = 60.0  ## so lange wartet eine angefangene auf ihren Sammler: Wer nur schnell Holz holt, findet sie noch offen
const FORGET_SECONDS: float = 600.0  ## was so lange nicht zufallen konnte, bleibt offen: Es liegt weit draußen, oder ringsum ist nichts mehr
const BESIDE: float = 2.5  ## so weit neben den Stufen ist noch jemand drin: Dort hat er eine Ader ausgegraben
const UNDERGROUND: float = 32.0  ## ist die Figur so nahe unter der Erde, bleibt jede Grube offen: Vielleicht kommt sie dort heraus

var _world: WorldAccess
var _villages: Array[Village]
var _player: Node3D
var _next: float = 0.0


func _init(world: WorldAccess, villages: Array[Village], player: Node3D) -> void:
	_world = world
	_villages = villages
	_player = player


## Hier hat ein Sammler einen Block weggegraben: an der Treppe stairs ([Anfang, Richtung]) oder sonst irgendwo ([]), nach einem Vorkommen knapp
## unter dem Gras oder auf dem Weg aus dem Boden heraus. Sieht man von oben hinein, kommt er später zurück. Einzelne Löcher einer Säule sind eine Grube.
static func remember(village: Village, world: WorldAccess, cell: Vector3i, stairs: Array = []) -> void:
	var top: int = world.generator.get_height(cell.x, cell.z)
	if cell.y > top or world.ground_y(cell.x, cell.z, top + 1) > cell.y:
		return
	if not stairs.is_empty():
		for pit: Array in village.pits:
			if pit[START] == stairs[0] and pit[WAY] == stairs[1]:
				pit[DUG].append(cell)
		return
	var start: Vector3i = cell + Vector3i(-1, 1, 0)
	var dug: Array = [cell]
	for pit: Array in village.pits:
		if pit[LAST] == 1 and pit[START].x == start.x and pit[START].z == start.z:
			start.y = mini(start.y, pit[START].y)
			dug = pit[DUG] + dug
			village.pits.erase(pit)
			break
	village.pits.append([start, Vector3i.RIGHT, top - start.y + 2, 1, 0.0, dug])


## now: Spielzeit in Sekunden. Sie steht auch im Spielstand, also stimmt USED nach dem Laden noch.
func tick(now: float) -> void:
	if now < _next:
		return
	_next = now + LOOK_SECONDS
	for village: Village in _villages:
		if not village.pits.is_empty():
			_look_at(village, village.pits.pop_front(), now)


## Fällt die Grube gerade zu, bleibt sie vorn, bis sie zu ist. Sonst kommt sie nach hinten, oder das Dorf vergisst sie: Sie ist zu, und keiner
## kommt wieder, oder jemand braucht sie. Ein einzelnes Loch gehört niemandem und wartet immer, denn am Vorkommen darunter geht es vielleicht weiter.
func _look_at(village: Village, pit: Array, now: float) -> void:
	var owners: Array[Node3D] = village.people().filter(func(unit: Villager) -> bool: return unit.has_pit(pit))
	var single: bool = pit[LAST] == 1
	if (single and pit[USED] == 0.0) or owners.any(func(unit: Villager) -> bool: return unit.has_pit(pit, true)) or _is_somebody_in(village, pit):
		pit[USED] = now
	elif not _world.is_area_loaded(AABB(pit[START], Vector3.ZERO).expand(pit[START] + pit[WAY] * pit[LAST] + Vector3i.DOWN * pit[STAIRS]).grow(2.0)):
		if single and now - float(pit[USED]) > FORGET_SECONDS:
			return
	elif (owners.is_empty() and not single) or now - float(pit[USED]) > KEEP_SECONDS:
		if _is_wanted(pit):
			return
		var cell: Variant = _next_cell(village, pit)
		if cell == null and owners.is_empty() and (pit[DUG].is_empty() or now - float(pit[USED]) > FORGET_SECONDS):
			return
		if cell != null:
			for unit: Villager in owners:
				unit.reopen_pit(pit)
			_world.fill_in(cell)
			var block: Dictionary = _world.blocks.get(_world.block_at(cell), {})
			Sounds.at(Sounds.of_block("place", block), Vector3(cell) + Vector3.ONE * 0.5)
			Effects.burst(cell, block)
			village.pits.push_front(pit)
			return
	village.pits.append(pit)


## Der nächste Block, der zurückkommt: der zuletzt gegrabene zuerst, also von hinten nach vorn und von unten nach oben. null = gerade keiner.
## Steht links und rechts nichts mehr (jemand hat dort eingeebnet), bleibt es so, sonst stünde da eine Säule aus Erde. Neben einem einzelnen Loch
## zählt jede Seite: Wohin der Graben lief, weiß es nicht. Liegt daneben noch ein Loch der Sammler, kommt erst das zurück.
func _next_cell(village: Village, pit: Array) -> Variant:
	var side := Vector3i(-pit[WAY].z, 0, pit[WAY].x)
	var beside: Array[Vector3i] = [side, -side]
	if pit[LAST] == 1:
		beside.append_array([pit[WAY], -pit[WAY]])
	for i: int in range(pit[DUG].size() - 1, -1, -1):
		var cell: Vector3i = pit[DUG][i]
		var firm: bool = beside.any(func(to: Vector3i) -> bool: return _world.is_solid(cell + to))
		if not firm and beside.any(func(to: Vector3i) -> bool:
				return village.pits.any(func(other: Array) -> bool: return other[DUG].has(cell + to))):
			continue
		pit[DUG].remove_at(i)
		if firm and not _world.is_solid(cell) and not village.has_house_at(cell):
			return cell
	return null


## Steht hier oder darüber noch gewachsener Boden?
func _has_roof(cell: Vector3i) -> bool:
	return range(cell.y, _world.generator.get_height(cell.x, cell.z) + 1).any(func(y: int) -> bool: return _world.is_solid(Vector3i(cell.x, y, cell.z)))


func _is_somebody_in(village: Village, pit: Array) -> bool:
	var figure: Vector3 = _player.global_position
	if Vector2(figure.x - pit[START].x, figure.z - pit[START].z).length() < UNDERGROUND and _has_roof(Vector3i(figure.floor()) + Vector3i.UP * 2):
		return true
	return is_inside(pit, figure) or village.all_units().any(func(unit: Node3D) -> bool: return is_inside(pit, unit.global_position))


## Ist dieser Punkt in der Grube, auf einer Stufe oder in einer Nische daneben? Wer oben am Rand steht, ist es nicht.
static func is_inside(pit: Array, feet: Vector3) -> bool:
	var from: Vector3 = feet - Vector3(pit[START]) - Vector3(0.5, 0.0, 0.5)
	var way := Vector3(pit[WAY])
	var along: float = from.dot(way)
	var across: float = absf(from.dot(Vector3(-way.z, 0.0, way.x)))
	if pit[LAST] == 1:
		return maxf(absf(along - 1.0), across) < BESIDE and from.y > -1.0 - BESIDE and from.y < float(pit[STAIRS]) - 1.5
	var above: float = from.y + minf(along, pit[STAIRS])  # so hoch über der Stufe
	return from.y < -0.5 and along > 0.0 and along < float(pit[LAST]) + BESIDE and across < BESIDE and above > -BESIDE and above < BESIDE


## Eine Fackel oder etwas, das die Figur hingesetzt hat: Hier geht jemand ein und aus.
func _is_wanted(pit: Array) -> bool:
	return range(1, int(pit[LAST]) + 1).any(func(step: int) -> bool:
		return Villager.quarry_step_blocks(pit[START], pit[WAY], step, pit[STAIRS]).any(
			func(cell: Vector3i) -> bool: return _world.by_hand.has(cell) or _world.is_torch(cell)))
