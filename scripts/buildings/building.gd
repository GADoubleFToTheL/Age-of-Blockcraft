class_name Building
extends StaticBody3D
## Ein fertiges Gebäude: einfacher Kasten mit Kollision. Größe und Farbe aus data/buildings.json.

var building_id: String
var data: Dictionary
var origin: Vector3i  ## untere Ecke (kleinstes x, y, z) in Block-Koordinaten
var size: Vector3i


func setup(id: String, building_data: Dictionary, corner: Vector3i) -> void:
	building_id = id
	data = building_data
	origin = corner
	size = size_of(building_data)
	position = Vector3(origin) + Vector3(size) / 2.0
	var box := BoxMesh.new()
	box.size = Vector3(size)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.html(String(building_data.get("color", "#ffffff")))
	box.material = material
	($Mesh as MeshInstance3D).mesh = box
	var shape := BoxShape3D.new()
	shape.size = Vector3(size)
	($Collision as CollisionShape3D).shape = shape


func get_aabb() -> AABB:
	return AABB(Vector3(origin), Vector3(size))


func is_dropoff() -> bool:
	return bool(data.get("dropoff", false))


static func size_of(building_data: Dictionary) -> Vector3i:
	var s: Array = building_data.get("size", [1, 1, 1])
	return Vector3i(int(s[0]), int(s[1]), int(s[2]))
