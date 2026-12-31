class_name Explosion
extends RefCounted
## Explosion einer Rakete ("explosion" in items.json/units.json) oder einer Fähigkeit: "radius" (Blöcke, so weit reicht der Schaden),
## "edge_damage" (Anteil des Schadens am Rand, in der Mitte 1), "building_factor" (so viel vom Schaden kommt an Gebäuden an),
## "crater" (Radius des Kraters; 0 = keiner), "sound" (sonst "explosion"), "color" (Farbe des Feuers). Zu sehen ist davon, was Effects.blast zeigt.
## Mit "take" (Callable, bekommt die Zelle) verschwinden nur die Blöcke, für die das true ergibt: Fähigkeiten sammeln sie ein.
## Schaden nehmen nur Feinde des Schützen. Unter Gebäuden bleibt der Boden stehen, sonst hingen sie in der Luft;
## unter Bäumen auch, sonst wüchsen sie nie nach. Am Ufer läuft der Krater voll, unter einem See bleibt der Grund heil.
## shortcut: Wände schützen nicht vor dem Schaden; bei Bedarf Combat.has_sight je Ziel prüfen.


static func blast(at: Vector3, damage: float, explosion: Dictionary, shooter: Node3D,
		world: WorldAccess, village: Village) -> void:
	Sounds.at(String(explosion.get("sound", "explosion")), at)
	var radius: float = float(explosion.get("radius", 3.0))
	if world != null:  # erst der Krater, dann der Schaden: Wer besiegt wird, sucht sich Platz auf dem Boden, der noch da ist
		var boxes: Array[AABB] = building_boxes(village)
		var take: Callable = explosion.get("take", Callable())
		var lake: int = world.generator.water
		for cell: Vector3i in crater_cells(at, float(explosion.get("crater", 0.0))):
			if at.y > lake - 1.0 and cell.y < lake and world.is_water(Vector3i(cell.x, lake, cell.z)):
				continue  # der Grund hält, also bleibt auch, was er zudeckt: Sonst wäre es darunter hohl
			if not carries_building(cell, boxes) and not carries_tree(cell, world.generator) and world.is_loaded(cell, 0) and not world.block_at(cell).is_empty() \
					and not world.is_water(cell) and world.flood_of(cell) != null and (take.is_null() or take.call(cell)):
				world.remove(cell)
	if village != null:
		for target: Node3D in Combat.targets_of(village.enemies):
			if Combat.is_alive(target):
				var amount: float = damage_at(damage, Combat.distance_to_box(at, Combat.aim_box_of(target)), radius,
					float(explosion.get("edge_damage", 0.25))) * (float(explosion.get("building_factor", 1.0)) if target is Building else 1.0)
				if amount > 0.0:
					target.call("take_damage", amount, shooter)
	Effects.blast(at, radius, Color(explosion.get("color", "#ff8a2a")))


## Schaden in dieser Entfernung: in der Mitte voll, bis zum Rand auf den Anteil edge gesunken, dahinter 0.
static func damage_at(damage: float, distance: float, radius: float, edge: float) -> float:
	return 0.0 if distance > radius or radius <= 0.0 else damage * lerpf(1.0, edge, distance / radius)


## Blöcke, deren Mitte höchstens radius von at entfernt ist, von oben nach unten: So kommt eine Fackel vor ihrem Boden dran und fällt nicht vorher um.
static func crater_cells(at: Vector3, radius: float) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if radius <= 0.0:
		return result
	var low := Vector3i((at - Vector3.ONE * radius).floor())
	var high := Vector3i((at + Vector3.ONE * radius).floor())
	for x: int in range(low.x, high.x + 1):
		for y: int in range(high.y, low.y - 1, -1):
			for z: int in range(low.z, high.z + 1):
				if at.distance_to(Vector3(x, y, z) + Vector3.ONE * 0.5) <= radius:
					result.append(Vector3i(x, y, z))
	return result


## Die Gebäude aller Völker, für carries_building.
static func building_boxes(village: Village) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for building: Node3D in ([] if village == null else village.all_buildings()):
		boxes.append((building as Building).get_aabb())
	return boxes


## Steht auf diesem Block (irgendwo darüber) eines dieser Gebäude?
static func carries_building(cell: Vector3i, boxes: Array[AABB]) -> bool:
	var middle: Vector3 = Vector3(cell) + Vector3.ONE * 0.5
	return boxes.any(func(box: AABB) -> bool:
		return middle.x > box.position.x and middle.x < box.end.x and middle.z > box.position.z and middle.z < box.end.z \
			and middle.y < box.end.y)


## Liegt dieser Block unter einem Baum der Welt (auch einem gefällten, der nachwächst)?
static func carries_tree(cell: Vector3i, generator: WorldGenerator) -> bool:
	var base: Vector3i = cell if generator == null else Forest.tree_of(generator, cell).get("base", cell)
	return cell.x == base.x and cell.z == base.z and cell.y < base.y
