extends GdUnitTestSuite
## Flimmernde Modelle finden: Liegen zwei verschiedenfarbige Flächen genau aufeinander und sieht man beide von derselben Seite, zeigt die
## Grafikkarte mal die eine, mal die andere (so war das Dach der Schmiede). Geprüft wird jedes Modell so, wie das Spiel es zusammensetzt:
## Gebäude aus allen Teilen samt Boden darunter, Einheiten mit ihrer Waffe, die Figur mit jedem Gegenstand, Geschosse.

const TOUCH: float = 0.0002  ## näher (in Blöcken) gilt als aufeinander; bei 0,00005 flimmern in 190 Blöcken Entfernung noch 12 % der Fläche, hier nichts (gemessen)
const AREA: float = 0.00001  ## so kleine Überschneidungen sieht niemand (3 x 3 Tausendstel Block)

var _images: Dictionary[Texture2D, Image] = {}


## Ein Dreieck, im Raum des ganzen Modells.
class Face:
	var points: PackedVector3Array
	var uvs: PackedVector2Array
	var material: BaseMaterial3D  ## null = Boden
	var plane: Plane  ## zeigt dorthin, von wo man das Dreieck sieht


func _face(points: PackedVector3Array, uvs: PackedVector2Array, material: BaseMaterial3D, plane: Plane) -> Face:
	var face := Face.new()
	face.points = points
	face.uvs = uvs
	face.material = material
	face.plane = plane
	return face


## Alle Dreiecke unter root. Was von beiden Seiten zu sehen ist, steht zweimal da. Mit Boden kommt die Oberseite der Blöcke dazu,
## und was flach darauf liegt, zählt von unten nicht.
func _faces_of(root: Node3D, on_ground: bool) -> Array[Face]:
	var faces: Array[Face] = []
	if on_ground:
		var ground := PackedVector3Array([Vector3(-100, 0, -100), Vector3(300, 0, -100), Vector3(-100, 0, 300)])
		faces.append(_face(ground, [], null, Plane(Vector3.UP, 0.0)))
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material == null:  # Figuren: figure.gdshader zeichnet das Bild aus dem Modell, auch nur von vorn
				material = mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			for i: int in range(0, arrays[Mesh.ARRAY_INDEX].size(), 3):
				var points: PackedVector3Array = []
				var uvs: PackedVector2Array = []
				for vertex: int in arrays[Mesh.ARRAY_INDEX].slice(i, i + 3):
					points.append(mesh.global_transform * arrays[Mesh.ARRAY_VERTEX][vertex])
					uvs.append(arrays[Mesh.ARRAY_TEX_UV][vertex] if arrays[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
				var plane := Plane(points[0], points[1], points[2])
				if plane.normal.is_zero_approx() or on_ground and plane.normal.y < -0.99 and absf(plane.d) < TOUCH:
					continue
				faces.append(_face(points, uvs, material, plane))
				if material.cull_mode == BaseMaterial3D.CULL_DISABLED:
					faces.append(_face(points, uvs, material, -plane))
	return faces


## Alle Stellen, an denen zwei verschiedenfarbige Flächen aufeinander liegen und von derselben Seite zu sehen sind.
func _flicker(root: Node3D, on_ground: bool = false) -> PackedStringArray:
	add_child(root)
	var found: PackedStringArray = []
	var faces: Array[Face] = _faces_of(root, on_ground)
	faces.sort_custom(func(a: Face, b: Face) -> bool: return a.plane.d < b.plane.d)
	for i: int in faces.size():
		for j: int in range(i + 1, faces.size()):
			if faces[j].plane.d - faces[i].plane.d > TOUCH:
				break
			if faces[i].plane.normal.dot(faces[j].plane.normal) < 0.999:
				continue
			var at: Variant = _overlap(faces[i], faces[j])
			if at == null or absf(faces[j].plane.distance_to(at)) > TOUCH:
				continue
			var colors: Array[Color] = [_color(faces[i], at), _color(faces[j], at)]
			if maxf(absf(colors[0].r - colors[1].r), maxf(absf(colors[0].g - colors[1].g), absf(colors[0].b - colors[1].b))) > 0.03:
				found.append("%s: #%s auf #%s" % [at, colors[0].to_html(false), colors[1].to_html(false)])
	return found


## Mitte der Fläche, in der sich zwei Dreiecke derselben Ebene überdecken, sonst null.
func _overlap(a: Face, b: Face) -> Variant:
	var x: Vector3 = a.points[0].direction_to(a.points[1])
	var y: Vector3 = a.plane.normal.cross(x)
	var flat: Array[PackedVector2Array] = []
	for face: Face in [a, b]:
		var outline: PackedVector2Array = []
		for point: Vector3 in face.points:
			outline.append(Vector2(point.dot(x), point.dot(y)))
		flat.append(outline)
	for part: PackedVector2Array in Geometry2D.intersect_polygons(flat[0], flat[1]):
		var area: float = 0.0
		var middle := Vector2.ZERO
		for i: int in part.size():
			area += part[i - 1].cross(part[i]) / 2.0
			middle += part[i] / part.size()
		if absf(area) > AREA:
			return x * middle.x + y * middle.y + a.plane.get_center()
	return null


## Farbe eines Dreiecks an dieser Stelle.
func _color(face: Face, at: Vector3) -> Color:
	if face.material == null:
		return Color.MAGENTA  # Boden: auf jeden Fall eine andere Farbe
	var color: Color = face.material.albedo_color
	if face.material.emission_enabled:
		color += face.material.emission
	var texture: Texture2D = face.material.albedo_texture
	if texture == null:
		return color
	if not _images.has(texture):
		_images[texture] = texture.get_image()
		_images[texture].decompress()
	var share: Vector3 = Geometry3D.get_triangle_barycentric_coords(at, face.points[0], face.points[1], face.points[2])
	var uv: Vector2 = face.uvs[0] * share.x + face.uvs[1] * share.y + face.uvs[2] * share.z
	return color * _images[texture].get_pixelv(Vector2i(uv.posmod(1.0) * Vector2(_images[texture].get_size())))


func _check(title: String, root: Node3D, on_ground: bool = false) -> void:
	auto_free(root)
	var found: PackedStringArray = _flicker(root, on_ground)
	assert_array(found).override_failure_message("%s flimmert, %d Stellen:\n%s" % [title, found.size(), "\n".join(found.slice(0, 5))]).is_empty()


func test_no_building_flickers() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	for id: String in buildings:
		if buildings[id].has("model"):
			_check("Gebäude '%s'" % id, Building.build_model(buildings[id]["model"]), true)


## Was bei den Funden steht, kennt buildings.json nicht.
func test_no_find_flickers() -> void:
	var world: Dictionary = GameData.load_json(GameData.WORLD_PATH)
	_check("Das Lager der Funde", Building.build_model(world["find_site"]["model"]), true)
	for id: String in world["finds"]:
		if world["finds"][id].has("site"):
			_check("Fund '%s'" % id, Building.build_model(world["finds"][id]["site"]["model"]), true)


## Auch nicht, was ein Gegner-Volk seinen Häusern und Leuten aufsteckt.
func test_no_part_of_a_nation_flickers() -> void:
	var buildings: Dictionary = GameData.load_json(GameData.BUILDINGS_PATH)
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	for nation: String in nations:
		var houses: Dictionary = nations[nation]["houses"]
		for id: String in houses:
			_check("%s: '%s'" % [nation, id], Building.build_model(buildings[id]["model"] + [houses[id]]), true)
		var people: Dictionary = nations[nation]["people"]
		for id: String in people:
			_check("%s: '%s'" % [nation, id], Figure.create(units[id if units.has(id) else "gatherer"]["model"], Player.BODY_HEIGHT, Color.WHITE, people[id]))


func test_no_unit_or_class_flickers() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	for id: String in units:
		_check_figure("Einheit '%s'" % id, units[id], units[id].has("ranged"))
	for id: String in classes:  # eigene Schleife: den Schützen gibt es als Einheit und als Klasse
		_check_figure("Klasse '%s'" % id, classes[id], true)  # im Startbildschirm hält jede Klasse ihre Waffe im Anschlag


func _check_figure(title: String, data: Dictionary, aims: bool) -> void:
	var figure: Figure = Figure.create(String(data["model"]), Player.BODY_HEIGHT, Color.WHITE)
	figure.hold(String(data.get("weapon", "")), aims)
	_check(title, figure)


func test_nothing_in_the_hand_or_in_the_air_flickers() -> void:
	var items: Dictionary = GameData.load_json(GameData.ITEMS_PATH)
	var hero: String = GameData.load_json(GameData.PLAYER_PATH)["model"]
	for id: String in items:
		var equipment: Dictionary = items[id].get("equipment", {})
		if equipment.has("model"):
			var figure: Figure = Figure.create(hero, Player.BODY_HEIGHT, Color.WHITE)
			figure.hold(String(equipment["model"]), equipment.has("ranged"))
			_check("Figur mit '%s'" % id, figure)
	var missiles: Array[String] = []
	for path: String in [GameData.UNITS_PATH, GameData.ITEMS_PATH, GameData.CLASSES_PATH]:
		_add_missiles(GameData.load_json(path), missiles)
	assert_int(missiles.size()).is_greater(1)
	for model: String in missiles:
		_check("Geschoss '%s'" % model, Models.weapon(model))


## Sammelt die Modelle aller Geschosse, die irgendwo in diesen Daten stehen.
func _add_missiles(data: Variant, missiles: Array[String]) -> void:
	if data is Dictionary and data.has("projectile_speed") and data.has("model") and not String(data["model"]) in missiles:
		missiles.append(String(data["model"]))
	for part: Variant in (data.values() if data is Dictionary else data if data is Array else []):
		_add_missiles(part, missiles)


## In der Karte zeigt die Grafikkarte verkleinerte Bilder, darin mischt sich, was nebeneinander liegt. Wo eine Fläche rundum läuft und sich wieder
## trifft, stößt der linke an den rechten Rand ihres Bildes: Malen beide nicht weit genug über die Kante hinaus (RAND in tools/malen), steht dort ein
## heller Strich, wie früher an Strohdächern und Mützen.
func test_seams_stay_closed_on_the_map() -> void:
	var models: Array[String] = ["res://assets/buildings/hut.glb", "res://assets/buildings/study.glb", "res://assets/buildings/barracks.glb"]
	for file: String in ResourceLoader.list_directory(Figure.MODEL_DIR):
		if file.ends_with(".glb"):
			models.append(Figure.MODEL_DIR + file)
	assert_int(models.size()).is_greater(10)
	for model: String in models:
		assert_float(_seam_gap(auto_free(Models.open(model)))).override_failure_message(model + ": Naht ist von weitem zu sehen").is_between(0.0, 0.03)
	var heads: Node3D = auto_free(Node3D.new())  # alle zusammen: Ein Kopf allein hat zu wenige Nähte für einen Mittelwert
	for dir_path: String in [Figure.FOE_DIR, Figure.FOE_DIR + "falcon/"]:
		for file: String in ResourceLoader.list_directory(dir_path):
			if file.ends_with(".glb"):
				heads.add_child(Models.open(dir_path + file))
	assert_float(_seam_gap(heads)).override_failure_message(Figure.FOE_DIR + ": Naht ist von weitem zu sehen").is_between(0.0, 0.03)


## Ohne Verkleinerungsstufen flimmert das Bild eines Modells, sobald es weiter weg ist. Godot liest neue Bilder ohne sie ein.
func test_pictures_on_models_stay_calm_from_afar() -> void:
	for dir_path: String in [Building.PART_DIR, Models.WEAPON_DIR, Figure.MODEL_DIR, Figure.MODEL_DIR + "arms/", Figure.MODEL_DIR + "nations/", Figure.FOE_DIR, Figure.FOE_DIR + "falcon/"]:
		var pictures: Array = Array(ResourceLoader.list_directory(dir_path)).filter(func(file: String) -> bool: return file.ends_with(".png"))
		assert_array(pictures).override_failure_message(dir_path + ": kein Bild gefunden").is_not_empty()
		for file: String in pictures:
			assert_bool((load(dir_path + file) as Texture2D).get_image().has_mipmaps()).override_failure_message(
				dir_path + file + ": mipmaps/generate=true fehlt in der .import-Datei").is_true()


## Wie verschieden die beiden Seiten aller Nähte im Mittel sind, wenn das Bild auf ein Achtel verkleinert ist (0..1, Farbe und Färbewert).
func _seam_gap(root: Node3D) -> float:
	var sum: float = 0.0
	var seams: int = 0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var small: Image = (mesh.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_texture.get_image().duplicate()  # ohne Bildschirm gibt es sonst das eine, das alle teilen
			var full: Vector2 = small.get_size()
			small.decompress()
			small.clear_mipmaps()
			for i: int in 3:
				small.shrink_x2()
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var first: Dictionary[Array, Vector2] = {}  # Ecke und Richtung -> ihre erste Stelle im Bild
			for i: int in arrays[Mesh.ARRAY_VERTEX].size():
				var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
				var key: Array = [arrays[Mesh.ARRAY_VERTEX][i].snappedf(0.002), arrays[Mesh.ARRAY_NORMAL][i].snappedf(0.05)]
				var way: Vector2 = ((uv - first.get_or_add(key, uv)) * full).abs()
				if way.x > 40.0 and way.y < 1.5:  # gleiche Höhe, anderes Ende
					var a: Color = _blend(small, uv)
					var b: Color = _blend(small, first[key])
					sum += maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))
					seams += 1
	assert_int(seams).is_greater(20)
	return sum / seams


## Farbe zwischen den vier Bildpunkten rundum, wie die Grafikkarte sie mischt.
func _blend(image: Image, uv: Vector2) -> Color:
	var at: Vector2 = uv * Vector2(image.get_size()) - Vector2(0.5, 0.5)
	var part: Vector2 = at - at.floor()
	var pixel := func(x: int, y: int) -> Color: return image.get_pixelv((Vector2i(at.floor()) + Vector2i(x, y)).clamp(Vector2i.ZERO, image.get_size() - Vector2i.ONE))
	return pixel.call(0, 0).lerp(pixel.call(1, 0), part.x).lerp(pixel.call(0, 1).lerp(pixel.call(1, 1), part.x), part.y)


## Findet die Prüfung überhaupt etwas? Zwei Werkbänke genau ineinander, eine davon rot, und eine Platte auf Höhe des Bodens.
func test_the_check_finds_known_faults() -> void:
	var twice: Node3D = auto_free(Building.build_model([{"part": "workbench"}, {"part": "workbench"}]))
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.RED
	for mesh: MeshInstance3D in twice.get_child(1).find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, red)
	assert_int(_flicker(twice).size()).is_greater(20)
	var ground: Node3D = auto_free(Building.build_model([{"part": "workbench", "at": [0, -0.7, 0]}]))  # Tischplatte auf Höhe des Bodens
	assert_int(_flicker(ground, true).size()).is_greater(1)


## Von jeder Oberfläche bleibt eine so, wie sie aus der Datei kam: Sonst übersetzt Godot ihren Shader für jedes weitere Modell neu.
func test_one_of_each_surface_stays_as_loaded() -> void:
	var root: Node3D = auto_free(Models.open("res://assets/buildings/hut.glb"))
	var used := (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
	assert_array([used.resource_name, used.vertex_color_use_as_albedo, (Models._as_loaded["haus"] as BaseMaterial3D).vertex_color_use_as_albedo]).is_equal(["haus", true, false])
