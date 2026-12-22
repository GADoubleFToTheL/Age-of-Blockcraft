class_name Models
extends RefCounted
## Kleine Helfer für fertige 3D-Modelle (Figuren, Waffen und Gebäude-Teile).

const WEAPON_DIR: String = "res://assets/weapons/"


## Waffe oder Geschoss aus assets/weapons/; null, wenn kein Name genannt ist oder die Datei fehlt.
static func weapon(model: String) -> Node3D:
	var path: String = WEAPON_DIR + model + ".glb"
	return null if model.is_empty() or not ResourceLoader.exists(path) else (load(path) as PackedScene).instantiate() as Node3D


## Der Platz, den alle Teile unter "root" zusammen einnehmen, in den Maßen von "root".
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


## Färbt nur dieses eine Modell ein (die Vorlage teilen sich alle, deshalb eigene Material-Kopien).
static func tint(root: Node3D, color: Color) -> void:
	if color == Color.WHITE:
		return
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface).duplicate() as BaseMaterial3D
			material.albedo_color *= color
			mesh.set_surface_override_material(surface, material)
