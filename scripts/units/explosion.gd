class_name Explosion
extends Node3D
## Explosion einer Rakete ("explosion" in items.json/units.json) oder einer Fähigkeit: "radius" (Blöcke, so weit reicht der Schaden),
## "edge_damage" (Anteil des Schadens am Rand, in der Mitte 1), "crater" (Radius des Kraters; 0 = keiner), "sound" (sonst "explosion").
## Mit "take" (Callable, bekommt die Zelle) verschwinden nur die Blöcke, für die das true ergibt: Fähigkeiten sammeln sie ein.
## Schaden nehmen nur Feinde des Schützen. Unter Gebäuden bleibt der Boden stehen, sonst hingen sie in der Luft;
## unter Bäumen auch, sonst wüchsen sie nie nach.
## shortcut: Wände schützen nicht vor dem Schaden; bei Bedarf Combat.has_sight je Ziel prüfen.

const SECONDS: float = 0.5  ## so lange ist die Wolke zu sehen


static func blast(root: Node, at: Vector3, damage: float, explosion: Dictionary, shooter: Node3D,
		world: WorldAccess, village: Village) -> void:
	Sounds.at(String(explosion.get("sound", "explosion")), at)
	var radius: float = float(explosion.get("radius", 3.0))
	if village != null:
		for target: Node3D in Combat.targets_of(village.enemies):
			if Combat.is_alive(target):
				var amount: float = damage_at(damage, Combat.distance_to_box(at, Combat.aim_box_of(target)), radius,
					float(explosion.get("edge_damage", 0.25)))
				if amount > 0.0:
					target.call("take_damage", amount, shooter)
	if world != null:
		var boxes: Array[AABB] = building_boxes(village)
		var take: Callable = explosion.get("take", Callable())
		for cell: Vector3i in crater_cells(at, float(explosion.get("crater", 0.0))):
			if not carries_building(cell, boxes) and not carries_tree(cell, world.generator) and world.is_loaded(cell, 0) and not world.block_at(cell).is_empty() \
					and (take.is_null() or take.call(cell)):
				if world.is_torch(cell + Vector3i.UP) and not take.is_null():
					take.call(cell + Vector3i.UP)  # am Rand steht sie selbst nicht mehr im Krater, fällt aber gleich um
				world.remove(cell)
	var cloud := Explosion.new()
	root.add_child(cloud)
	cloud.global_position = at
	cloud._show(radius)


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


## Wolke, die aufgeht, von Feuer zu Rauch wird und verschwindet.
func _show(radius: float) -> void:
	var cloud: Node3D = Models.weapon("smoke")
	if cloud == null:
		queue_free()
		return
	add_child(cloud)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.75, 0.25)
	for mesh: MeshInstance3D in cloud.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	var full: Vector3 = Vector3.ONE * radius * 1.4 / Models.bounds_of(cloud).size.x
	cloud.scale = full * 0.2
	var tween: Tween = create_tween()
	tween.tween_property(cloud, "scale", full, SECONDS * 0.4).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color", Color(0.85, 0.3, 0.1), SECONDS * 0.4)
	tween.tween_property(material, "albedo_color", Color(0.25, 0.25, 0.27, 0.0), SECONDS * 0.6)
	tween.tween_callback(queue_free)
