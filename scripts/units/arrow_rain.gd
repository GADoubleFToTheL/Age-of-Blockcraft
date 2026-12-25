class_name ArrowRain
extends Node3D
## Pfeilregen (Fähigkeit): Welle um Welle fallen Pfeile auf eine Stelle; ist eine unten, nimmt jeder Gegner im Umkreis Schaden.
## Die Pfeile selbst sind nur fürs Auge.

const PAUSE: float = 0.5  ## Sekunden zwischen zwei Wellen
const HEIGHT: float = 10.0  ## so hoch über der Stelle erscheinen die Pfeile
const ARROWS: int = 10  ## Pfeile je Welle
const LOOK: Dictionary = {"model": "arrow", "projectile_speed": 24.0, "lands": "arrow_hit"}

var _ability: Dictionary
var _player: Player
var _world: WorldAccess
var _wave: int = 0
var _wait: float = 0.0


## ability: "damage" je Welle, "radius" und "seconds".
static func fall(root: Node, at: Vector3, ability: Dictionary, player: Player, world: WorldAccess) -> void:
	var rain := ArrowRain.new()
	rain._ability = ability
	rain._player = player
	rain._world = world
	root.add_child(rain)
	rain.global_position = at


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += PAUSE
	if _wave > 0:
		for foe: Node3D in Combat.around(Combat.targets_of(_player.village.enemies), global_position, float(_ability["radius"])):
			foe.call("take_damage", float(_ability["damage"]), _player)
	if _wave >= roundi(float(_ability["seconds"]) / PAUSE):
		queue_free()
		return
	_wave += 1
	if _wave > 1:  # beim ersten klingt die Fähigkeit selbst
		Sounds.at("bow", global_position)
	for i: int in ARROWS:
		var side: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * float(_ability["radius"])  # sqrt: überall gleich dicht
		var top: Vector3 = global_position + Vector3(side.x, HEIGHT + randf() * 2.0, side.y)
		var ground: int = _world.ground_y(floori(top.x), floori(top.z), floori(top.y))
		if ground > global_position.y - HEIGHT:
			Arrow.create(get_parent(), top, Vector3(top.x, ground, top.z), 0.0, LOOK, null, null)
