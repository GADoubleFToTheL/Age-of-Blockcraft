class_name Figure
extends Node3D
## Sichtbare Gestalt einer Einheit oder der Spielfigur: ein Modell aus assets/units/ mit seinen Bewegungen.
## Welches Modell, steht als "model" in data/units.json bzw. data/player.json.

const MODEL_DIR: String = "res://assets/units/"

var _animations: AnimationPlayer


## Modell laden, auf "height" Blöcke Höhe bringen und einfärben.
## Gibt null zurück, wenn kein Modell genannt ist oder die Datei fehlt – dann bleibt die schlichte Form.
static func create(model: String, height: float, tint: Color) -> Figure:
	var path := MODEL_DIR + model + ".glb"
	if model == "" or not ResourceLoader.exists(path):
		return null
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	scene.scale = Vector3.ONE * height / bounds_of(scene).size.y
	scene.rotation.y = PI  # die Modelle schauen nach +Z, Einheiten laufen nach -Z
	var figure := Figure.new()
	figure.add_child(scene)
	figure._animations = scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if tint != Color.WHITE:
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var material := mesh.get_active_material(0).duplicate() as BaseMaterial3D
			material.albedo_color = tint
			mesh.material_override = material
	return figure


## Der Platz, den alle Teile eines Modells zusammen einnehmen (in den Maßen des Modells).
static func bounds_of(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var to_root := Transform3D()
		var node: Node3D = mesh
		while node != root:
			to_root = node.transform * to_root
			node = node.get_parent() as Node3D
		var box: AABB = to_root * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


## Welche Bewegung zu sehen ist. Laufen geht vor, damit niemand im Stehen über den Boden rutscht.
static func animation_for(moving: bool, working: bool, attacking: bool) -> String:
	if moving:
		return "walk"
	if attacking:
		return "attack-melee-right"
	if working:
		return "interact-right"
	return "idle"


## Bewegung zeigen. Eine zu Ende gelaufene Bewegung beginnt beim nächsten Aufruf von vorn.
func play(animation: String) -> void:
	if _animations != null and _animations.current_animation != animation and _animations.has_animation(animation):
		_animations.play(animation, 0.15)
