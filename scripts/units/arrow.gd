class_name Arrow
extends MeshInstance3D
## Geschoss (Pfeil): fliegt gerade zu der Stelle, an der das Ziel beim Schuss stand.
## Es trifft, wenn das Ziel bei der Ankunft noch dort ist; wer weiterläuft, weicht aus. Gebäude stehen still.
## Tempo und Trefferbreite kommen aus dem Block "ranged" der Einheit (units.json).

var _target: Node3D
var _aim: Vector3
var _damage: float
var _speed: float
var _hit_radius: float
var _shooter: Node3D


## Schießt von from auf target; root ist der Knoten, unter dem der Pfeil fliegt.
static func shoot(root: Node, from: Vector3, target: Node3D, damage: float, ranged: Dictionary, shooter: Node3D) -> Arrow:
	var arrow := Arrow.new()
	arrow._target = target
	arrow._aim = Combat.box_of(target).get_center()
	arrow._damage = damage
	arrow._speed = float(ranged.get("projectile_speed", 20.0))
	arrow._hit_radius = float(ranged.get("hit_radius", 0.8))
	arrow._shooter = shooter
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.7)
	arrow.mesh = box
	root.add_child(arrow)
	arrow.global_position = from
	if not from.is_equal_approx(arrow._aim):
		arrow.look_at(arrow._aim, Vector3.UP if absf((arrow._aim - from).normalized().y) < 0.99 else Vector3.RIGHT)
	return arrow


## Trifft ein Geschoss, das bei aim ankommt, dieses Ziel (Kasten box)?
static func hits(aim: Vector3, box: AABB, hit_radius: float) -> bool:
	return Combat.distance_to_box(aim, box) <= hit_radius


func _process(delta: float) -> void:
	var step: float = _speed * delta
	if global_position.distance_to(_aim) > step:
		global_position = global_position.move_toward(_aim, step)
		return
	if Combat.is_alive(_target) and hits(_aim, Combat.box_of(_target), _hit_radius):
		_target.call("take_damage", _damage, _shooter if is_instance_valid(_shooter) else null)
	queue_free()
