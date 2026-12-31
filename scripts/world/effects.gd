class_name Effects
extends Node3D
## Zeigt alles Kurzlebige: Aufblitzen, Besiegte, Splitter, Staub, Feuer, steckende Pfeile. Was Sounds fürs Ohr ist, ist Effects fürs Auge:
## Der Rest des Spiels nennt nur, was geschieht, z. B. Effects.burst(…), und legt nie eigene Teilchen an.
## Ohne Welt (Startbildschirm, Tests) tun die Aufrufe nichts. Beim Speichern zählt nichts davon mit.
## Splitter und Wolken sind je ein Vorrat für das ganze Spiel: Das Programm schreibt nur, wo, wohin und wann eins losfliegt, den Flug rechnet
## die Grafikkarte (splinter.gdshader, puff.gdshader). Darum kosten fliegende Teilchen den Prozessor nichts.

enum { CHIP, PUFF }  ## Splitter und Wolke

const MOST: Array[int] = [384, 192]  ## so viele Splitter und Wolken gibt es, für beide Völker zusammen; ist alles unterwegs, geht das Älteste
const MOST_FALLEN: int = 24  ## ebenso Besiegte …
const MOST_STUCK: int = 32  ## … und steckende Pfeile
const MOST_BURSTS: int = 4  ## so viele Blöcke zerspringen in einem Bild: Ein Krater nimmt bis zu 65 auf einmal weg
const CLOUD: float = 0.88  ## so weit reicht die Farbe in jedem der vier Bilder von smoke.png, 1 = bis an seinen Rand
const CHIP_VIEW: float = 24.0  ## weiter weg ist ein Splitter kleiner als drei Bildpunkte
const TURNING: float = 0.25  ## so viele Sekunden dreht sich ein Besiegter beim Umfallen dorthin, wo Platz ist
const LYING: float = 1.8  ## so viele Sekunden nach dem letzten Treffer verblasst ein Besiegter …
const FADING: float = 0.6  ## … und so lange dauert das
const STICKING: float = 6.0  ## so lange steckt ein Pfeil …
const DEEP: float = 0.25  ## … und so tief seine Spitze
const GRAVITY: float = 16.0  ## Blöcke je Sekunde², wie in splinter.gdshader
const SLANT: float = deg_to_rad(40.0)  ## so schräg steckt er im Boden
const SHINING: float = 0.5  ## so lange leuchtet eine Explosion, wie ihr Feuer
const DAZZLING: float = 10.0  ## näher als so viele Umkreise füllt eine Explosion so viel vom Bild, dass ihr Blitz zählt
const SINKING: float = 0.7  ## so viele Sekunden versinkt ein Haus in seinem Staub
const WOOD: Dictionary = {"color": "#e8b06c", "sound": "wood", "texture": "planks"}  ## frisches Holz: So sehen Späne aus, die Kerbe im Stamm und die Splitter eines Hauses, …
const FRESH := Color(1.42, 1.36, 1.18)  ## … heller als die Bretter, deren Bild sie tragen, …
const DUST := Color("#b9aa92")  ## … und das ist sein Staub
const SPRAY: Dictionary = {"color": "#d3e9ec"}  ## Tropfen aus einem See
const SPARKS: int = 5  ## so viele glühende Streifen fliegen von einem Getroffenen …
const EMBERS: int = 4  ## … und so viele runde Funken …
const CHEST: float = 1.15  ## … aus dieser Höhe über seinen Füßen; trifft die Figur, dorthin, wohin sie zielt
const BODY := Vector2(0.6, 1.65)  ## aber nicht tiefer und nicht höher
const STAR: float = 3.0  ## damit wird eine Wolke zum Stern, der den Treffer zeigt (puff.gdshader)
const EYES: float = 4.0  ## näher als so viele Blöcke füllt ein Getroffener so viel vom Bild, dass sein Aufleuchten als Blitz zählt

static var _node: Effects

var _world: WorldAccess
var _fallen: Array[Fallen] = []
var _stuck: Array[Stuck] = []
var _pools: Array[MultiMesh] = []
var _looks: Array[ShaderMaterial] = []
var _shown: Array[MultiMeshInstance3D] = []
var _until: Array[float] = [1.0, 1.0]  ## so lange fliegt aus diesem Vorrat noch etwas; am Anfang kurz, damit der Shader hinter dem Ladebild fertig wird
var _next: Array[int] = [0, 0]  ## je Vorrat: dieses Teilchen fliegt als nächstes
var _now: float = 0.0  ## Uhr aller Teilchen, steht im Esc-Menü
var _broken: Array[Array] = []  ## seit dem letzten Bild verschwundene Blöcke: [Mitte, Block]
var _flashed: float = -INF  ## seit dann leuchtet das Licht
var _dazzled: float = -INF  ## so spät war der letzte helle Ball in der Nähe
var _lit: Array[float] = []  ## wann in der letzten Sekunde dicht vor den Augen etwas aufleuchtete
var _light := OmniLight3D.new()  ## eins für alle Explosionen


## Ein Besiegter: Von ihm ist nur noch die sichtbare Gestalt da. Er ist kein Ziel, steht niemandem im Weg und zählt nirgends mit.
class Fallen:
	var figure: Figure
	var age: float = 0.0
	var speed: float = 0.0  ## so schnell fällt er, wenn der Boden unter ihm weg ist


## Ein Pfeil oder Speer, der danebenging: nur noch sein Aussehen.
class Stuck:
	var look: Node3D
	var cell: Vector3i  ## Block, in dem er steckt
	var age: float = 0.0


func setup(world: WorldAccess) -> void:
	_world = world
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF  # sonst gleitet Neues einen Rechenschritt lang von dort herüber, wo das Alte lag
	for kind: int in [CHIP, PUFF]:
		_add_pool(kind)
	_light.visible = false
	_light.omni_attenuation = 0.7  # wie bei Fackeln
	add_child(_light)


func _add_pool(kind: int) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/effects/%s.gdshader" % ["splinter", "puff"][kind])
	if kind == PUFF:
		look.set_shader_parameter("picture", load("res://assets/effects/smoke.png"))
	else:
		look.set_shader_parameter("pictures", BlockLibrary.picture_stack())
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.use_custom_data = true
	pool.mesh = BoxMesh.new() if kind == CHIP else _octagon()
	pool.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	pool.instance_count = MOST[kind]
	for i: int in MOST[kind]:
		pool.set_instance_transform(i, Transform3D(Vector3(0.001, 0.0, 0.0), Vector3(0.0, 0.001, -1000.0), Vector3(0.0, 0.0, 0.001), Vector3.ZERO))  # längst vorbei
	var node := MultiMeshInstance3D.new()
	node.multimesh = pool
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_pools.append(pool)
	_looks.append(look)
	_shown.append(node)


## Achteck um eine gemalte Wolke. Ein Viereck wäre zu drei Fünfteln leer, und ein leerer Bildpunkt kostet die Grafikkarte so viel wie ein voller.
static func _octagon() -> ArrayMesh:
	var drawing := SurfaceTool.new()
	drawing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 8:
		var corner: Vector2 = Vector2.from_angle(TAU * i / 8.0) * CLOUD / 2.0 / cos(PI / 8.0)
		drawing.set_uv(Vector2(0.5 + corner.x, 0.5 - corner.y))
		drawing.add_vertex(Vector3(corner.x, corner.y, 0.0))
	for i: int in range(2, 8):
		for corner: int in [0, i, i - 1]:  # im Uhrzeigersinn: Von hinten gesehen dreht Godot das Licht um, und die Wolken werden dunkel
			drawing.add_index(corner)
	return drawing.commit()


func _enter_tree() -> void:
	_node = self


func _exit_tree() -> void:
	if _node == self:  # beim Wechsel in die nächste Welt ist die neue vielleicht schon da
		_node = null


## Hinter dem Ladebild blitzt und verblasst einmal ein Bewaffneter vor der Kamera, im ersten Bild des Spiels ist er wieder weg. Sonst richtet
## sich die Grafikkarte erst beim ersten Treffer und beim ersten Besiegten darauf ein, und das Bild stockt. units: data/units.json.
static func rehearse(units: Dictionary) -> void:
	var armed: Array = units.values().filter(func(unit: Dictionary) -> bool: return unit.has("weapon"))
	if _node == null or armed.is_empty():
		return
	var figure: Figure = Figure.create(String(armed[0].get("model", "")), Player.BODY_HEIGHT, Color.WHITE)
	if figure == null:
		return
	figure.hold(String(armed[0]["weapon"]))
	_node.get_viewport().get_camera_3d().add_child(figure)
	figure.position = Vector3(0.0, -1.0, -3.0)
	figure.strike(Vector3.ZERO)
	(figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_overlay = Figure.shine(Color.WHITE)  # ein Teil zeigt, wie eine Fähigkeit leuchtet
	figure.slash()
	SwingArc.trail(figure, [Transform3D.IDENTITY, Transform3D(Basis(Vector3.LEFT, 1.0), Vector3.ZERO)], true)  # der eigene in der Ich-Sicht ist anders gebaut
	figure.fade(0.5)
	AbilityRing.spread(figure, figure.global_position, 1.0, Color.WHITE)
	var fallen := Fallen.new()
	fallen.figure = figure
	fallen.age = LYING + FADING
	_node._fallen.append(fallen)


## Getroffen: Die Gestalt hellt kurz auf und zuckt vom Angreifer weg. Auf dessen Seite strahlt ein Stern auf, dazu Funken und etwas Staub.
static func hit(figure: Figure, attacker: Node3D) -> void:
	if _node == null or figure == null:
		return
	var from: Vector3 = figure.global_position - figure.global_basis.z if attacker == null else attacker.global_position
	var out: Vector3 = ((from - figure.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	var at: Vector3 = figure.global_position + Vector3.UP * CHEST + out * 0.35
	if attacker is Player:
		var eye: Transform3D = _node.get_viewport().get_camera_3d().global_transform
		at.y = figure.global_position.y + clampf(eye.origin.y - eye.basis.z.y * eye.origin.distance_to(at) - figure.global_position.y, BODY.x, BODY.y)
	var seen: bool = figure.is_visible_in_tree() and _node._is_near(at)  # unsichtbar ist die eigene Gestalt in der Ich-Sicht
	var bright: bool = not seen or _node._may_shine(at, attacker is Player)
	figure.strike(from, bright)
	if not seen:
		return
	for i: int in SPARKS if bright else 2:
		_node._throw(CHIP, at + _any(0.06), out * randf_range(0.5, 2.0) + _any(randf_range(2.0, 4.5)) + Vector3.UP * randf_range(0.5, 1.5),
			randf_range(0.12, 0.24), randf_range(0.18, 0.32), CHEST, Color(1.0, 0.78, 0.36, 0.8), 0.0, 0.0, 2.0)
	if bright:
		for i: int in EMBERS:
			_node._throw(PUFF, at, out * randf_range(0.5, 1.5) + _any(randf_range(2.0, 4.0)), randf_range(0.05, 0.09), randf_range(0.25, 0.4), 1.0,
				Color(1.0, 0.72, 0.3, 2.0), 0.0, figure.global_position.y)
		_node._throw(PUFF, at + out * 0.15, Vector3.ZERO, randf_range(0.8, 1.0), 0.13, 1.0, Color(1.0, 0.8, 0.36, STAR))
		_node._throw(PUFF, at + out * 0.1, out * 0.7 + _any(0.4), 0.8, 0.4, 0.55, _shade(DUST, 0.08), 0.0, figure.global_position.y)


## Mehr als drei große Blitze in der Sekunde machen manche Menschen krank. Darum leuchten dicht vor den Augen alle Getroffenen zusammen
## höchstens dreimal in der Sekunde auf. Wen die Figur selbst trifft (mine), geht vor: Die anderen kommen nur dran, wenn dort eine Sekunde
## lang nichts war.
func _may_shine(at: Vector3, mine: bool) -> bool:
	if get_viewport().get_camera_3d().global_position.distance_to(at) > EYES:
		return true
	_lit = _lit.filter(func(time: float) -> bool: return _now - time < 1.0)
	if not _lit.has(_now):  # derselbe Schlag trifft vielleicht mehrere
		if _lit.size() >= (3 if mine else 1):
			return false
		_lit.append(_now)
	return true


## Besiegt: Die Einheit ist sofort weg, ihre Gestalt fällt um, bleibt einen Augenblick liegen und verblasst.
static func fall(figure: Figure) -> void:
	if _node == null or figure == null:
		return
	figure.reparent(_node)
	var free: Array = [0.0, PI / 2.0, -PI / 2.0, PI].filter(func(turn: float) -> bool:  # nach hinten, zur Seite, notfalls nach vorn
		return _node._has_room(figure.global_position, figure.global_basis.z.rotated(Vector3.UP, turn)))
	figure.collapse("slump" if free.is_empty() else "die")
	var turning: Tween = figure.create_tween().set_parallel()
	if free.is_empty():  # in die Mitte des Lochs, sonst steckten Arm und Bein in der Wand
		turning.tween_property(figure, "position:x", floorf(figure.position.x) + 0.5, TURNING)
		turning.tween_property(figure, "position:z", floorf(figure.position.z) + 0.5, TURNING)
	else:
		turning.tween_property(figure, "rotation:y", figure.rotation.y + free[0], TURNING)
	var fallen := Fallen.new()
	fallen.figure = figure
	_node._fallen.append(fallen)
	if _node._fallen.size() > MOST_FALLEN:
		_node._fallen.pop_front().figure.queue_free()


## Ein Schlag auf einen Block (box): Splitter fliegen dem entgegen, der bei from steht. Nur rufen, wenn auch der Ton kam, so gehört beides zusammen.
static func chips(box: AABB, from: Vector3, block: Dictionary, many: int, size: float = 0.07) -> void:
	if _node == null or not _node._is_near(box.get_center()):
		return
	var at: Vector3 = from.clamp(box.position, box.end)
	var out: Vector3 = at.direction_to(from)
	var drop: float = at.y - _node._ground_under(at + out * 0.3)
	for i: int in many:
		_node._splinter(block, at + _any(0.12), out * randf_range(1.2, 2.4) + _any(1.0) + Vector3.UP * randf_range(0.8, 2.0),
			size * randf_range(0.7, 1.3), 0.8, drop)


## Ein Block ist weg: Er zerspringt und staubt. Verschwinden viele zugleich, sieht man es nur bei ein paar davon, über den Krater verteilt.
## Leer ({}) ist Luft: Auch die räumt ein Bauplatz weg.
static func burst(cell: Vector3i, block: Dictionary) -> void:
	var middle: Vector3 = Vector3(cell) + Vector3.ONE * 0.5
	if _node != null and not block.is_empty() and _node._is_near(middle):
		_node._broken.append([middle, block])


func _shatter(middle: Vector3, block: Dictionary) -> void:
	var dust: Color = Color(block.get("color", "#ff00ff")).lerp(Color("#d8cdb8"), 0.4)
	var ground: float = _ground_under(middle)
	var thin: bool = block.has("model") or block.has("mesh")  # eine Fackel: wenige Späne aus ihrem Stiel, kein Staub
	for i: int in 4 if thin else 12:
		var off := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * (Vector3(0.3, 1.0, 0.3) if thin else Vector3.ONE)
		var at: Vector3 = middle + off * 0.8
		_splinter(block, at, off * randf_range(2.0, 4.5) + Vector3.UP * randf_range(1.0, 2.6), randf_range(0.08, 0.17), 1.0, at.y - ground)
	for i: int in 0 if thin else 2:
		_throw(PUFF, middle + _any(0.2), _any(0.8), 1.3, 0.6, 0.5, _shade(dust, 0.05), 0.0, ground)


## Ein Haus (box) ist getroffen: Dort, wo es dem bei from am nächsten ist, fliegen Splitter und Staub. Auch nur rufen, wenn der Ton kam.
static func knock(box: AABB, from: Vector3) -> void:
	chips(box, from, WOOD, 3, 0.14)
	if _node == null:
		return
	var at: Vector3 = from.clamp(box.position, box.end)
	var out: Vector3 = at.direction_to(from)
	_node._throw(PUFF, at + out * 0.6, out + _any(0.5), 2.0, 0.7, 0.85, _shade(DUST, 0.08), 0.0, box.position.y)


## Ein Haus (box) stürzt ein: Sein Modell neigt sich und versinkt in seinem Staub. null = Es hat keins, dann staubt es nur.
static func collapse(model: Node3D, box: AABB) -> void:
	if _node == null:
		return
	var foot: float = box.position.y
	var middle: Vector3 = box.get_center()
	var half: Vector3 = box.size / 2.0
	var width: float = clampf(maxf(half.x, half.z) * 1.5, 2.0, 5.0)
	for i: int in 16:  # schießt ringsum am Fuß heraus
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / 16.0)
		var wall: Vector3 = out / maxf(absf(out.x) / half.x, absf(out.z) / half.z)
		var at: Vector3 = Vector3(middle.x, foot + width * 0.2, middle.z) + wall + out * 0.4  # davor: Zu Wänden hin läuft eine Wolke aus
		_node._throw(PUFF, at, out * randf_range(1.5, 3.5), width * randf_range(0.8, 1.2), randf_range(1.2, 1.9), 0.9, _shade(DUST, 0.08),
			0.0 if i % 2 == 0 else randf_range(0.0, 0.25), foot)
	for i: int in 8:
		_node._throw(PUFF, middle + half * Vector3(randf_range(-0.7, 0.7), randf_range(-0.7, 0.4), randf_range(-0.7, 0.7)), _any(0.6),
			width * randf_range(0.8, 1.2), randf_range(1.0, 1.6), 0.85, _shade(DUST, 0.08), randf_range(0.05, 0.4), foot)
	for i: int in 24:
		var off := half * Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 0.6), randf_range(-1.0, 1.0))
		_node._splinter(WOOD, middle + off, (off * Vector3(1.0, 0.0, 1.0)).normalized() * randf_range(1.5, 4.0) + Vector3.UP * randf_range(1.0, 3.0),
			randf_range(0.1, 0.24), 1.3, middle.y + off.y - foot)
	if model == null:
		return
	model.reparent(_node)
	var sink: Tween = _node.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_property(model, "position:y", model.position.y - maxf(box.size.y, Models.bounds_of(model).end.y) - 0.3, SINKING)
	sink.tween_property(model, "rotation", model.rotation + Vector3(deg_to_rad(5.0), 0.0, deg_to_rad(-7.0)), SINKING / 2.0).set_ease(Tween.EASE_OUT)  # der Ruck
	sink.chain().tween_callback(model.queue_free)


## Explosion, radius = so weit reicht der Schaden: ein heller Ball, dann Feuer, das zu Rauch wird, Funken und ein Licht.
static func blast(at: Vector3, radius: float, color: Color) -> void:
	if _node == null:
		return
	var ground: float = at.y
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		ground = minf(ground, _node._ground_under(at + side * radius + Vector3.UP))  # neben dem Krater, am Hang der tiefste
	# Mehr als drei große Blitze in der Sekunde machen manche Menschen krank: Solange eine nahe Explosion leuchtet, raucht die nächste nahe nur
	var camera: Camera3D = _node.get_viewport().get_camera_3d()
	var near: bool = camera == null or camera.global_position.distance_to(at) < radius * DAZZLING
	var free: bool = _node._now - _node._dazzled >= SHINING
	var glows: bool = free or not near
	if glows:
		_node._throw(PUFF, at + Vector3.UP * 0.4, Vector3.ZERO, radius * 2.2, 0.12, 1.0, Color(1.0, 0.92, 0.72, 2.0), 0.0, ground)
	if free:  # das eine Licht bleibt bei der nahen
		_node._flashed = _node._now
		if near:
			_node._dazzled = _node._now
			_node._lit.append(_node._now)
		_node._light.global_position = at + Vector3.UP * 2.0
		_node._light.omni_range = radius * 3.0
		_node._light.light_color = color.lerp(Color.WHITE, 0.3)
	for i: int in 10:
		var out: Vector3 = _any(1.0)
		out.y = absf(out.y) * 0.9
		_node._throw(PUFF, at + out * radius * 0.15, out * radius * randf_range(1.6, 2.8), radius * randf_range(0.75, 1.05), randf_range(0.8, 1.2), 0.95,
			Color(color, 1.0) if glows else _shade(Color("#7d756f"), 0.1), 0.0, ground)
	for i: int in 6:
		_node._throw(PUFF, at + _any(radius * 0.4) + Vector3.UP * 0.6, _any(0.6) + Vector3.UP * randf_range(1.5, 3.5), radius * randf_range(1.0, 1.35),
			randf_range(1.5, 2.1), 0.65, _shade(Color("#7d756f"), 0.1), randf_range(0.1, 0.3), ground)
	for i: int in 16:
		_node._throw(CHIP, at, _any(randf_range(7.0, 12.0)) + Vector3.UP * 3.0, randf_range(0.06, 0.12), randf_range(0.35, 0.6), 0.0,
			Color(1.0, 0.62, 0.18, 1.0 if glows else 0.0))
	_node._hurl(at, radius)


## Was der Krater hergab, fliegt im Bogen heraus und bleibt ringsum liegen. In einem See ist das nur Wasser: Sein Grund bleibt heil.
func _hurl(at: Vector3, radius: float) -> void:
	var wet: bool = _world.is_water(Vector3i((at + Vector3.UP * 0.1).floor()))
	var torn: Array[Array] = _broken.filter(func(entry: Array) -> bool: return at.distance_to(entry[0]) <= radius)
	for i: int in 24 if wet or not torn.is_empty() else 0:
		var entry: Array = [at + _any(radius * 0.4), SPRAY] if wet else torn.pick_random()
		var start := Vector3(entry[0].x, at.y, entry[0].z)
		var up: float = randf_range(5.0, 10.0)
		var out: Vector3 = (start - at) * randf_range(1.0, 2.5)
		var ground: float = _ground_under(start + out * 2.0 * up / GRAVITY)
		_splinter(entry[1], start, out + Vector3.UP * up, randf_range(0.12, 0.26), 1.6, start.y - ground)


## Eine kleine Rauchwolke hinter einer Rakete oder Feuerkugel.
static func trail(at: Vector3) -> void:
	if _node != null:
		_node._throw(PUFF, at, _any(0.2), 0.7, 0.7, 0.75, _shade(Color("#b9b1a8"), 0.06), 0.0, -1000.0)


## Pulverrauch vor der Mündung eines Geschützes, das in Richtung way schießt.
static func smoke(at: Vector3, way: Vector3) -> void:
	if _node == null:
		return
	for i: int in 9:
		_node._throw(PUFF, at + way * i * 0.12, way * i * 0.7 + _any(0.5) + Vector3.UP * 0.3, randf_range(0.8, 1.3), randf_range(0.8, 1.5), 0.85,
			_shade(Color("#d3ccc2"), 0.06), 0.0, -1000.0)


## Ein Geschoss, das danebenging, bleibt noch stecken. Nur sein Aussehen wandert hierher, es selbst endet wie jedes andere.
static func stick(arrow: Node3D) -> void:
	if _node == null:
		return
	var ahead: Vector3 = -arrow.global_basis.z
	var stuck := Stuck.new()
	stuck.cell = Vector3i((arrow.global_position + ahead * DEEP).floor())
	if not _node._world.is_solid(stuck.cell):  # Einheiten zielen auf die Körpermitte: Was vorbeifliegt, landet einen halben Block weiter im Boden
		var at: Vector3 = arrow.global_position + ahead * 0.5
		var ground: int = _node._world.ground_y(floori(at.x), floori(at.z), floori(at.y), 4)
		if ground == -1000:
			return
		stuck.cell = Vector3i(floori(at.x), ground - 1, floori(at.z))
		arrow.global_position = Vector3(at.x, ground, at.z)
		ahead = (ahead * Vector3(1.0, 0.0, 1.0)).normalized() * cos(SLANT) + Vector3.DOWN * sin(SLANT)
		arrow.global_basis = Basis.looking_at(ahead, Vector3.UP if absf(ahead.normalized().y) < 0.99 else Vector3.RIGHT)
	stuck.look = arrow.get_child(0) as Node3D
	var tip: float = -(stuck.look.transform * Models.bounds_of(stuck.look)).position.z
	stuck.look.position.z += tip - DEEP  # im Flug sitzt die Mitte am Ziel, ein Speer steckte sonst bis zum Griff im Block
	stuck.look.reparent(_node)
	_node._stuck.append(stuck)
	if _node._stuck.size() > MOST_STUCK:
		_node._stuck.pop_front().look.queue_free()


func _process(delta: float) -> void:
	_now += delta
	_broken.shuffle()
	for entry: Array in _broken.slice(0, MOST_BURSTS):
		_shatter(entry[0], entry[1])
	_broken.clear()
	for kind: int in [CHIP, PUFF]:
		_looks[kind].set_shader_parameter("now", _now)
		_shown[kind].visible = _now < _until[kind]
	_light.light_energy = 5.0 * pow(maxf(0.0, 1.0 - (_now - _flashed) / SHINING), 2.0)
	_light.visible = _light.light_energy > 0.0
	_fallen = _fallen.filter(_lies.bind(delta))
	_stuck = _stuck.filter(_sticks.bind(delta))


## Ein Bild weiter; false = er ist weg.
func _lies(fallen: Fallen, delta: float) -> bool:
	fallen.age += delta
	if fallen.age >= LYING + FADING:
		fallen.figure.queue_free()
		return false
	if fallen.age > LYING:
		fallen.figure.fade((fallen.age - LYING) / FADING)
	fallen.speed += GRAVITY * delta
	var at: Vector3 = fallen.figure.global_position + Vector3.DOWN * fallen.speed * delta
	if _world.is_solid(Vector3i(at.floor())):
		at.y = floorf(at.y) + 1.0
		fallen.speed = 0.0
	if at != fallen.figure.global_position:
		fallen.figure.global_position = at
	return true


## Ebenso ein Pfeil: Er verschwindet auch, sobald sein Block weg ist.
func _sticks(stuck: Stuck, delta: float) -> bool:
	stuck.age += delta
	if stuck.age < STICKING and _world.is_solid(stuck.cell):
		return true
	stuck.look.queue_free()
	return false


## Ein Splitter von diesem Block: Er trägt ein Stück von seinem Bild, ohne Bild seine Farbe. Holz gibt schmale, helle Späne. Zahlen wie bei _throw.
func _splinter(block: Dictionary, at: Vector3, speed: Vector3, size: float, life: float, drop: float) -> void:
	var wood: bool = block.get("sound") == "wood"
	var fresh: bool = wood and randf() < 0.6  # der Rest ist Rinde
	var from: Dictionary = WOOD if fresh else block
	var side: int = BlockLibrary.any_side(from)
	_throw(CHIP, at, speed, size * (1.5 if wood else 1.0), life, drop, _shade(FRESH if fresh else Color.WHITE if side > 0 else Color(from.get("color", "#ff00ff")), 0.14), 0.0, side,
		1.0 if wood else 0.0)


## Schickt ein Teilchen los; was die Zahlen bedeuten, lesen die beiden Shader genau so wieder heraus. size in Blöcken, life in Sekunden.
## last: beim Splitter, wie viele Blöcke tiefer er liegen bleibt, bei der Wolke ihre Deckkraft. color.a: 0 = matt, ab 1 = glüht.
## more: beim Splitter der Platz seines Bildes (BlockLibrary.any_side), bei der Wolke die Höhe des Bodens, zu dem hin sie ausläuft.
## slim: 0 = Würfel, 1 = Span, viermal so lang wie dick, 2 = Funke, noch dünner und immer in Flugrichtung.
func _throw(kind: int, at: Vector3, speed: Vector3, size: float, life: float, last: float, color: Color, delay: float = 0.0, more: float = 0.0,
		slim: float = 0.0) -> void:
	var i: int = _next[kind]
	_next[kind] = (i + 1) % MOST[kind]
	# Die Startzeit steht hier und nicht unten: Auf PCs ohne Vulkan merkt sich Godot die Zahlen dort nur grob, nach einer halben Stunde auf 1 bis 2 Sekunden
	_pools[kind].set_instance_transform(i, Transform3D(Vector3(size, more, slim), Vector3(0.0, life, _now + delay), Vector3(0.0, 0.0, maxf(last, 0.01)), at))
	_pools[kind].set_instance_color(i, color.srgb_to_linear())
	_pools[kind].set_instance_custom_data(i, Color(speed.x, speed.y, speed.z))
	_until[kind] = maxf(_until[kind], _now + delay + life)
	_shown[kind].visible = true


func _is_near(at: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_to(at) <= CHIP_VIEW


## Höhe des Bodens darunter, höchstens sechs Blöcke tief gesucht.
func _ground_under(at: Vector3) -> float:
	var cell := Vector3i(at.floor())
	for i: int in 6:
		if _world.is_solid(cell + Vector3i.DOWN):
			break
		cell.y -= 1
	return cell.y


## Kann ein Besiegter in dieser Richtung liegen? Nichts ist im Weg, und überall ist Boden darunter. Wer in der Luft ist, landet erst.
func _has_room(foot: Vector3, way: Vector3) -> bool:
	foot.y = _ground_under(foot + Vector3.UP * 0.1)
	for far: float in [0.6, 1.2, 1.8]:  # bis zum Helm
		var cell := Vector3i((foot + way * far).floor())
		if _world.is_solid(cell) or not _world.is_solid(cell + Vector3i.DOWN):
			return false
	var knee: Vector3 = foot + Vector3.UP * 0.4
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(knee, knee + way * 1.8, 1)).is_empty()  # ein Haus


## Irgendeine Richtung, so lang.
static func _any(length: float) -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * length


## Dieselbe Farbe, zufällig bis zu diesem Anteil heller oder dunkler, und ohne Glut.
static func _shade(color: Color, by: float) -> Color:
	var light: float = randf_range(1.0 - by, 1.0 + by)
	return Color(color.r * light, color.g * light, color.b * light, 0.0)
