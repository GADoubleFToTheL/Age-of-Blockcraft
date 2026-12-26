class_name Arrow
extends Node3D
## Geschoss: Pfeil, Kugel, Rakete oder Feuerkugel. Werte aus dem Block "ranged" der Einheit (units.json) oder der Waffe
## (items.json) oder aus der Fähigkeit (classes.json).
## Einheiten schießen auf ein Ziel (shoot): das Geschoss fliegt gerade zu der Stelle, an der das Ziel beim Schuss stand,
## und trifft, wenn es bei der Ankunft noch dort ist; wer weiterläuft, weicht aus.
## Die Figur zielt frei (fire): das Geschoss fliegt geradeaus, bis es einen Feind, ein Gebäude oder einen Block trifft.
## Mit "explosion" platzt es am Ende (siehe Explosion).

const MODEL_LENGTH: float = 0.6  ## so lang ist ein Geschoss mit eigenem Modell ("model"), wenn "length" nichts anderes sagt
const PUFFS: float = 1.5  ## Rakete und Feuerkugel: alle so viele Blöcke ein Rauchwölkchen
const EYE: float = 3.5  ## so nah vor der Kamera sieht man kein fremdes Geschoss: Nachts wäre jedes ein Blitz (WCAG 2.3.1)

var hidden: float = 1.0  ## so weit fliegt der eigene Schuss unsichtbar: sonst hinge er riesig neben der Waffe vor der Kamera

var _target: Node3D
var _aim: Vector3
var _damage: float
var _speed: float
var _hit_radius: float
var _shooter: Node3D
var _explosion: Dictionary
var _world: WorldAccess
var _building_factor: float  ## so viel vom Schaden kommt an Gebäuden an
var _energy: float  ## so viel Energie bekommt die Figur, wenn sie damit trifft
var _village: Village  ## Volk des Schützen: seine Gegner nehmen Schaden, er selbst und seine Leute nicht
var _lands: String  ## Ton, wenn es in Boden, Block oder eigenem Gebäude stecken bleibt ("lands")
var _start: Vector3
var _flown: float = 0.0  ## Blöcke seit dem letzten Rauchwölkchen
var _free: bool = false  ## freier Schuss der Figur: _aim ist nur das Ende der Reichweite


## Schießt von from auf target; root ist der Knoten, unter dem das Geschoss fliegt. world wird nur für Explosionen gebraucht.
static func shoot(root: Node, from: Vector3, target: Node3D, damage: float, ranged: Dictionary, shooter: Node3D,
		world: WorldAccess = null) -> Arrow:
	var arrow: Arrow = create(root, from, Combat.box_of(target).get_center(), damage, ranged, shooter, world)
	arrow._target = target
	Sounds.at(String(ranged.get("sound", "")), from)
	if shooter != null:
		arrow._village = shooter.get("village") as Village
	return arrow


## Freier Schuss von from in Richtung aim, höchstens "range" Blöcke weit.
static func fire(root: Node, from: Vector3, aim: Vector3, damage: float, ranged: Dictionary, shooter: Node3D,
		world: WorldAccess, village: Village) -> Arrow:
	var end: Vector3 = from + from.direction_to(aim) * float(ranged.get("range", 60.0))
	var arrow: Arrow = create(root, from, end, damage, ranged, shooter, world)
	arrow._village = village
	arrow._free = true
	arrow._start = from
	arrow.visible = false
	if ranged.has("sound"):
		Sounds.ui(String(ranged["sound"]))  # die eigene Waffe geht im Gefecht nie unter
	return arrow


## Das Geschoss selbst. Ohne Ziel und ohne Volk fliegt es nur fürs Auge und verschwindet bei aim.
static func create(root: Node, from: Vector3, aim: Vector3, damage: float, ranged: Dictionary, shooter: Node3D,
		world: WorldAccess) -> Arrow:
	var arrow := Arrow.new()
	arrow._aim = aim
	arrow._damage = damage
	arrow._speed = float(ranged.get("projectile_speed", 20.0))
	arrow._hit_radius = float(ranged.get("hit_radius", 0.8))
	arrow._building_factor = float(ranged.get("building_factor", 1.0))
	arrow._energy = float(ranged.get("energy_on_hit", 0.0))
	arrow._explosion = ranged.get("explosion", {})
	arrow._lands = String(ranged.get("lands", ""))
	arrow._shooter = shooter
	arrow._world = world
	arrow.add_child(_shape(ranged))
	root.add_child(arrow)
	arrow.global_position = from
	if not from.is_equal_approx(aim):
		arrow.look_at(aim, Vector3.UP if absf((aim - from).normalized().y) < 0.99 else Vector3.RIGHT)
	return arrow


## Aussehen: Modell aus assets/weapons/ ("model"), Feuerkugel ("ball" = Durchmesser des Kerns) oder ein schmaler Stab –
## mit "color" leuchtend (Leuchtspur).
static func _shape(ranged: Dictionary) -> Node3D:
	var model: Node3D = Models.weapon(String(ranged.get("model", "")))
	if model != null:
		model.scale = Vector3.ONE * float(ranged.get("length", MODEL_LENGTH)) / Models.bounds_of(model).size.y
		model.rotation.x = -PI / 2.0  # das Modell steht aufrecht, geflogen wird nach -Z
		return model
	if ranged.has("ball"):
		return _fireball(float(ranged["ball"]), Color.html(String(ranged["color"])))
	var stick := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.7)
	if ranged.has("color"):
		box.material = _glowing(Color.html(String(ranged["color"])))
	stick.mesh = box
	return stick


## Glühender Kern, ringsum Flammen in dieser Farbe.
static func _fireball(size: float, color: Color) -> Node3D:
	var core := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = size / 2.0
	ball.height = size
	ball.material = _glowing(Color(1.0, 0.9, 0.6))
	core.mesh = ball
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flames := Sprite3D.new()
	flames.texture = load("res://assets/effects/flame.png")
	flames.pixel_size = size * 3.5 / flames.texture.get_width()
	flames.modulate = color
	flames.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	core.add_child(flames)
	return core


static func _glowing(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


## Trifft ein Geschoss, das bei aim ankommt, dieses Ziel (Kasten box)?
static func hits(aim: Vector3, box: AABB, hit_radius: float) -> bool:
	return Combat.distance_to_box(aim, box) <= hit_radius


func _process(delta: float) -> void:
	var step: float = _speed * delta
	_flown += step
	if not _explosion.is_empty() and _flown >= PUFFS:
		_flown = 0.0
		Effects.trail(global_position)
	if _free:
		var left: float = global_position.distance_to(_aim)
		_fly_free(minf(step, left), step >= left)
	elif global_position.distance_to(_aim) > step:
		global_position = global_position.move_toward(_aim, step)
		var camera: Camera3D = get_viewport().get_camera_3d()
		visible = camera == null or camera.global_position.distance_to(global_position) > EYE
	else:
		global_position = _aim
		_land(_target if Combat.is_alive(_target) and hits(_aim, Combat.box_of(_target), _hit_radius) else null)


## Ein Stück geradeaus (last = das letzte bis zum Ende der Reichweite): trifft das Erste im Weg – Feind, Gebäude (auch das eigene, das nimmt aber keinen Schaden) oder Block.
func _fly_free(step: float, last: bool) -> void:
	var direction: Vector3 = -global_basis.z
	var block: VoxelRaycastResult = null if _world == null else _world.raycast(global_position, direction, step)
	var reach: float = step if block == null else minf(step, block.distance)
	var foes: Array[Node3D] = Combat.targets_of(_village.enemies).filter(Combat.is_alive)
	var thing: Node3D = Combat.pick(foes + _village.buildings, global_position, direction, reach)
	if thing != null:
		global_position += direction * Combat.ray_distance(thing, global_position, direction)
		_land(thing if thing in foes else null)
		return
	global_position += direction * reach
	visible = visible or global_position.distance_to(_start) >= hidden
	if block != null or last:
		_land(null)


## Ende des Flugs: mit "explosion" platzt es (das trifft auch das Ziel selbst), sonst nimmt nur das Ziel Schaden.
func _land(target: Node3D) -> void:
	var shooter: Node3D = _shooter if is_instance_valid(_shooter) else null
	if target != null and shooter is Player:
		(shooter as Player).abilities.gain(_energy)
	if not _explosion.is_empty():
		Explosion.blast(global_position, _damage, _explosion, shooter, _world, _village)
	elif target != null:
		target.call("take_damage", _damage * (_building_factor if target is Building else 1.0), shooter)
	elif not _lands.is_empty():
		Sounds.at(_lands, global_position)
		Effects.stick(self)
	queue_free()
