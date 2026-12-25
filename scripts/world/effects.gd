class_name Effects
extends Node3D
## Zeigt alles Kurzlebige. Was Sounds fürs Ohr ist, ist Effects fürs Auge: Der Rest des Spiels nennt nur, was geschieht, z. B. Effects.hit(…).
## Ohne Welt (Startbildschirm, Tests) tun die Aufrufe nichts. Beim Speichern zählt nichts davon mit.

const MOST_FALLEN: int = 24  ## beide Völker zusammen; ist es voll, geht der Älteste
const LYING: float = 1.8  ## so viele Sekunden nach dem letzten Treffer verblasst ein Besiegter …
const FADING: float = 0.6  ## … und so lange dauert das
const GRAVITY: float = 16.0  ## Blöcke je Sekunde²

static var _node: Effects

var _world: WorldAccess
var _fallen: Array[Fallen] = []


## Ein Besiegter: Von ihm ist nur noch die sichtbare Gestalt da. Er ist kein Ziel, steht niemandem im Weg und zählt nirgends mit.
class Fallen:
	var figure: Figure
	var age: float = 0.0
	var speed: float = 0.0  ## so schnell fällt er, wenn der Boden unter ihm weg ist


func setup(world: WorldAccess) -> void:
	_world = world
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF  # sonst gleitet Neues einen Rechenschritt lang von dort herüber, wo das Alte lag


func _enter_tree() -> void:
	_node = self


func _exit_tree() -> void:
	if _node == self:  # beim Wechsel in die nächste Welt ist die neue vielleicht schon da
		_node = null


## Getroffen: Die Gestalt blitzt auf und zuckt vom Angreifer weg.
static func hit(figure: Figure, attacker: Node3D) -> void:
	if _node != null and figure != null:
		figure.strike(figure.global_position - figure.global_basis.z if attacker == null else attacker.global_position)


## Besiegt: Die Einheit ist sofort weg, ihre Gestalt fällt um, bleibt einen Augenblick liegen und verblasst.
static func fall(figure: Figure) -> void:
	if _node == null or figure == null:
		return
	figure.reparent(_node)
	figure.collapse()
	var fallen := Fallen.new()
	fallen.figure = figure
	_node._fallen.append(fallen)
	if _node._fallen.size() > MOST_FALLEN:
		_node._fallen.pop_front().figure.queue_free()


func _process(delta: float) -> void:
	_fallen = _fallen.filter(_lies.bind(delta))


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
