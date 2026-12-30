class_name Combat
extends RefCounted
## Kampf-Regeln, die Figur, Einheiten und Gebäude gemeinsam benutzen.
## Ein Ziel ist ein Node3D mit village, health, take_damage(amount, attacker) und einem Kasten (box_of).

const BAR: QuadMesh = preload("res://assets/ui/health_bar.tres")
const PERSON: float = 0.8  ## so breit ist der Lebensbalken eines Menschen, jeder andere gehört zu einem Haus
const LEAN: float = 1.0  ## so weit beugt sich ein Schütze über den Rand, auf dem er steht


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


## Nächstes lebendes Ziel im Umkreis max_distance, sonst null. Wer näher als min_distance steht, zählt nicht. Für Gebäude gilt das nicht:
## Sie kommen niemandem nahe, und wer daneben steht und sie angreifen soll, stünde sonst nur herum.
static func nearest(targets: Array[Node3D], from: Vector3, max_distance: float, min_distance: float = 0.0) -> Node3D:
	var best: Node3D = null
	var best_distance: float = max_distance
	for target: Node3D in targets:
		if not is_alive(target):
			continue
		var distance: float = distance_to_box(from, box_of(target))
		if distance <= best_distance and (distance >= min_distance or target is Building):
			best_distance = distance
			best = target
	return best


## Alle lebenden Ziele im Umkreis radius von center. Immer eine neue Liste: wer besiegt wird, verschwindet aus der des Dorfes.
static func around(targets: Array[Node3D], center: Vector3, radius: float) -> Array[Node3D]:
	return targets.filter(func(target: Node3D) -> bool: return is_alive(target) and distance_to_box(center, box_of(target)) <= radius)


## Freie Schussbahn von from nach to? (kein Block dazwischen, mit through_trees zählen Stamm und Laub nicht)
static func has_sight(world: WorldAccess, from: Vector3, to: Vector3, through_trees: bool = false) -> bool:
	return from.is_equal_approx(to) or world.raycast(from, from.direction_to(to), from.distance_to(to), through_trees) == null


## Von wo ein Schütze freie Schussbahn nach to hat, der bei feet steht: aus Augenhöhe (height). Steht das Ziel unter ihm, auch über den Rand
## gebeugt: Sonst verdeckte ihm die eigene Mauer, wer an ihrem Fuß steht. null = verdeckt.
static func clear_eye(world: WorldAccess, feet: Vector3, height: float, to: Vector3) -> Variant:
	var eye: Vector3 = feet + Vector3.UP * height
	if has_sight(world, eye, to):
		return eye
	var over: Vector3 = eye + Vector3(clampf(to.x - eye.x, -LEAN, LEAN), 0.0, clampf(to.z - eye.z, -LEAN, LEAN))
	return over if to.y < feet.y - 1.0 and has_sight(world, eye, over) and has_sight(world, over, to) else null


## Ist ein kampffähiger Gegner (Einheit mit Schaden) dieser Völker näher als radius?
static func soldier_near(villages: Array[Village], from: Vector3, radius: float) -> bool:
	return targets_of(villages, false).any(func(target: Node3D) -> bool:
		return target is Unit and (target as Unit).can_fight() and target.global_position.distance_to(from) < radius)


## Entfernung, in der der Strahl das Ziel trifft; INF, wenn er vorbeigeht, auch durch ein offenes Tor hindurch.
static func ray_distance(target: Node3D, from: Vector3, direction: Vector3) -> float:
	var first: float = INF
	for box: AABB in (target as Building).get_aim_parts() if target is Building else [box_of(target)]:
		var hit: Variant = box.intersects_ray(from, direction)
		if hit != null:
			first = minf(first, from.distance_to(hit))
	return first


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


## Lebensbalken über einem Menschen oder Gebäude dieses Volkes (assets/ui/health_bar.gdshader).
static func make_health_bar(width: float, village: Village) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	bar.mesh = BAR
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.extra_cull_margin = width  # der Shader macht ihn breiter und in der Ferne größer
	bar.set_instance_shader_parameter(&"width", width)
	bar.set_instance_shader_parameter(&"foe", float(_is_foe(village)))
	if _is_foe(village):
		bar.set_instance_shader_parameter(&"foe_color", village.tint)
	show_health(bar, 1.0, village)
	return bar


## ratio: 1 = volles Leben. Dann bleibt über einem Gegner nur sein Dreieck, ihn soll man immer erkennen. Ein heiles Haus zeigt gar nichts.
static func show_health(bar: MeshInstance3D, ratio: float, village: Village) -> void:
	bar.visible = ratio < 1.0 or (_is_foe(village) and bar.get_instance_shader_parameter(&"width") == PERSON)
	bar.set_instance_shader_parameter(&"ratio", clampf(ratio, 0.0, 1.0))


## Kampfmusik, wenn der Treffer die eigene Seite trifft oder von der Figur kommt.
static func sound_battle(target: Node3D, village: Village, attacker: Node3D) -> void:
	if attacker is Player or (village != null and not village.is_foe):
		Sounds.battle(target.global_position)


static func _is_foe(village: Village) -> bool:
	return village != null and village.is_foe
