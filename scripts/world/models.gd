class_name Models
extends RefCounted
## Kleine Helfer für fertige 3D-Modelle (Figuren, Waffen und Gebäude-Teile).

const WEAPON_DIR: String = "res://assets/weapons/"
const HEAD: String = "head"  ## so heißt im Modell das Material von Klinge oder Werkzeug-Kopf


## Waffe, Werkzeug oder Geschoss aus assets/weapons/; null, wenn kein Name genannt ist oder die Datei fehlt.
## color färbt nur Klinge oder Kopf – so reicht ein Modell für Holz, Stein, Bronze und Eisen. Schusswaffen haben keinen.
## Ohne color behält er die Farbe des Modells.
## Alle Modelle: Griff im Nullpunkt, Lauf oder Schneide nach -Z, Stiel und Oberseite nach +Y.
static func weapon(model: String, color: Color = Color.TRANSPARENT) -> Node3D:
	var path: String = WEAPON_DIR + model + ".glb"
	if model.is_empty() or not ResourceLoader.exists(path):
		return null
	var result := (load(path) as PackedScene).instantiate() as Node3D
	if color != Color.TRANSPARENT:
		_change_materials(result, func(material: BaseMaterial3D) -> void:
			if material.resource_name == HEAD:
				material.albedo_color = color)
	return result


## Mündung einer Schusswaffe in ihren eigenen Maßen: die Mitte ihrer vordersten Punkte.
static func muzzle_of(root: Node3D) -> Vector3:
	var front := AABB()
	var limit: float = bounds_of(root).position.z + 0.01
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for point: Vector3 in mesh.mesh.get_faces():
			point = mesh.transform * point if mesh != root else point
			if point.z <= limit:
				front = AABB(point, Vector3.ZERO) if first else front.expand(point)
				first = false
	return front.get_center()


## Gegenstand in der Ich-Sicht: er wird gezeichnet, als wäre er näher, damit er nicht in der Wand verschwindet,
## wenn man direkt davor steht.
static func show_in_front(root: Node3D) -> void:
	_change_materials(root, draw_in_front)


static func draw_in_front(material: BaseMaterial3D) -> void:
	material.use_z_clip_scale = true
	material.z_clip_scale = 0.1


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


## Färbt nur dieses eine Modell ein.
static func tint(root: Node3D, color: Color) -> void:
	if color != Color.WHITE:
		_change_materials(root, func(material: BaseMaterial3D) -> void: material.albedo_color *= color)


## Ändert die Materialien nur dieses einen Modells (die Vorlage teilen sich alle, deshalb eigene Kopien).
static func _change_materials(root: Node3D, change: Callable) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface).duplicate() as BaseMaterial3D
			change.call(material)
			mesh.set_surface_override_material(surface, material)
