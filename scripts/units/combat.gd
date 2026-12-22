class_name Combat
extends RefCounted
## Kampf-Regeln, die Figur, Einheiten und Gebäude gemeinsam benutzen.
## Ein Ziel ist ein Node3D mit village, health, take_damage(amount, attacker) und einem Kasten (box_of).

const BAR_HEIGHT: float = 0.12


## Schaden nach Abzug der Rüstung: mindestens 1, damit jeder Treffer zählt. Ohne Schaden (z. B. Sammler) bleibt es 0.
## strength (0 … 1) ist die Aufladung des Schlags der Figur. Sie wird erst nach der Rüstung verrechnet –
## sonst käme ein schwacher Schlag an der Rüstung vorbei und Dauerklicken lohnte sich.
static func damage_after_armor(damage: float, armor: float, strength: float = 1.0) -> float:
	return 0.0 if damage <= 0.0 else maxf(1.0, damage - armor) * strength


## Der Platz, den ein Ziel einnimmt (Gebäude, Einheit oder Figur).
static func box_of(target: Node3D) -> AABB:
	return (target as Building).get_aabb() if target is Building else target.call("get_body_aabb")


## Der sichtbare Kasten eines Ziels: bei Gebäuden bis zum Dach, das über den Platz aus "size" hinausragen kann.
static func aim_box_of(target: Node3D) -> AABB:
	return (target as Building).get_aim_aabb() if target is Building else box_of(target)


## Einheiten und Gebäude dieser Völker, dazu ihre Figur (leader), wenn sie eine haben.
static func targets_of(villages: Array[Village], with_buildings: bool = true) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for village: Village in villages:
		result.append_array(village.units)
		if with_buildings:
			result.append_array(village.buildings)
		if is_instance_valid(village.leader):
			result.append(village.leader)
	return result


## Lebt das Ziel noch (nicht besiegt, nicht gelöscht)? Ohne Typ, weil ein schon gelöschtes Ziel sonst nicht übergeben werden darf.
## Die Figur zählt kurz nach ihrem Tod nicht als Ziel ("untargetable").
static func is_alive(target: Variant) -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion() and float(target.get("health")) > 0.0 \
		and target.get("untargetable") != true


## Abstand von einem Punkt zum Rand eines Kastens (0 = im Kasten).
static func distance_to_box(point: Vector3, box: AABB) -> float:
	return point.distance_to(point.clamp(box.position, box.end))


## Nächstes lebendes Ziel im Umkreis max_distance, sonst null.
static func nearest(targets: Array[Node3D], from: Vector3, max_distance: float) -> Node3D:
	var best: Node3D = null
	var best_distance: float = max_distance
	for target: Node3D in targets:
		if not is_alive(target):
			continue
		var distance: float = distance_to_box(from, box_of(target))
		if distance <= best_distance:
			best_distance = distance
			best = target
	return best


## Alle lebenden Ziele im Umkreis radius von center. Immer eine neue Liste: wer besiegt wird, verschwindet aus der des Dorfes.
static func around(targets: Array[Node3D], center: Vector3, radius: float) -> Array[Node3D]:
	return targets.filter(func(target: Node3D) -> bool: return is_alive(target) and distance_to_box(center, box_of(target)) <= radius)


## Freie Schussbahn von from nach to? (kein Block dazwischen)
static func has_sight(world: WorldAccess, from: Vector3, to: Vector3) -> bool:
	return from.is_equal_approx(to) or world.raycast(from, from.direction_to(to), from.distance_to(to)) == null


## Entfernung, in der der Strahl das Ziel trifft; INF, wenn er vorbeigeht.
static func ray_distance(target: Node3D, from: Vector3, direction: Vector3) -> float:
	var hit: Variant = aim_box_of(target).intersects_ray(from, direction)
	return INF if hit == null else from.distance_to(hit)


## Nächstes Ziel, das der Strahl innerhalb von max_distance trifft, sonst null.
static func pick(targets: Array[Node3D], from: Vector3, direction: Vector3, max_distance: float) -> Node3D:
	var best: Node3D = null
	var best_distance: float = max_distance
	for target: Node3D in targets:
		var distance: float = ray_distance(target, from, direction)
		if distance <= best_distance:
			best_distance = distance
			best = target
	return best


## Schlichter Lebensbalken, der sich immer zur Kamera dreht. Unsichtbar, solange nichts fehlt.
static func make_health_bar(width: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, BAR_HEIGHT)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	quad.material = material
	var bar := MeshInstance3D.new()
	bar.mesh = quad
	bar.visible = false
	return bar


## ratio: 1 = volles Leben (Balken aus), darunter schrumpft er und wird von Grün zu Rot.
static func show_health(bar: MeshInstance3D, ratio: float) -> void:
	bar.visible = ratio < 1.0
	bar.scale.x = clampf(ratio, 0.02, 1.0)
	((bar.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(0.9, 0.15, 0.1).lerp(Color(0.2, 0.85, 0.2), clampf(ratio, 0.0, 1.0))
