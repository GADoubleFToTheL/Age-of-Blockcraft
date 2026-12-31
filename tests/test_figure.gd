extends GdUnitTestSuite
## Modelle für Einheiten und Spielfigur: Auswahl der Bewegung, Größe, Volksfarbe, Daten.


func test_walking_wins_over_working_and_fighting() -> void:
	assert_str(Figure.animation_for(false, false, false)).is_equal("idle")
	assert_str(Figure.animation_for(true, false, false)).is_equal("walk")
	assert_str(Figure.animation_for(true, true, true)).is_equal("walk")
	assert_str(Figure.animation_for(false, true, false)).is_equal("interact-right")
	assert_str(Figure.animation_for(false, true, true)).is_equal("attack-melee-right")
	assert_str(Figure.animation_for(false, true, true, false, 0, false)).is_equal("guard")


func test_missing_model_keeps_the_plain_shape() -> void:
	assert_object(Figure.create("", 1.7, Color.WHITE)).is_null()
	assert_object(Figure.create("gibt-es-nicht", 1.7, Color.WHITE)).is_null()


func test_model_is_scaled_to_body_height_and_knows_its_moves() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.7, Color.WHITE))
	assert_object(figure).is_not_null()
	for move: String in ["idle", "walk", "interact-right", "attack-melee-right"]:
		assert_bool(figure._animations.has_animation(move)).override_failure_message("Bewegung '%s' fehlt" % move).is_true()


## Alle Körper sind gleich groß, egal was auf dem Kopf sitzt. Der Hut passt in die Klassenauswahl.
func test_a_hat_does_not_shrink_the_body() -> void:
	for id: String in _models():
		var figure: Figure = auto_free(Figure.create(_models()[id], 1.7, Color.WHITE))
		var bounds: AABB = figure.transform * Models.bounds_of(figure)
		assert_float(bounds.position.y).override_failure_message("%s steht nicht auf dem Boden: %.3f" % [id, bounds.position.y]).is_equal_approx(0.0, 0.02)
		add_child(figure)
		var neck: float = (figure.find_child("head", true, false) as Node3D).global_position.y
		assert_float(neck).override_failure_message("%s: Kopf sitzt bei %.3f" % [id, neck]).is_equal_approx(1.9 * 1.7 / 2.7, 0.01)
		assert_float(bounds.end.y).override_failure_message("%s ist %.2f hoch" % [id, bounds.end.y]).is_between(1.7, 2.05)


## Der weiche Fleck unter den Füßen liegt nur auf dem Gelände, nie auf Schuhen oder Häusern. Wer besiegt am Boden liegt, hat keinen mehr.
func test_a_soft_shade_lies_under_everybody() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.7, Color.WHITE))
	var scene: SceneState = (load("res://scenes/world.tscn") as PackedScene).get_state()
	var ground: int = 0
	for i: int in scene.get_node_count():
		for property: int in scene.get_node_property_count(i):
			if scene.get_node_property_name(i, property) == &"render_layers_mask":
				ground = scene.get_node_property_value(i, property)
	assert_int(ground & figure._shade.cull_mask).is_equal(Figure.GROUND_LAYER)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		assert_int(mesh.layers & figure._shade.cull_mask).is_equal(0)
	assert_bool(figure._shade.visible).is_true()
	figure.collapse("die")
	assert_bool(figure._shade.visible).is_false()


## Wer fällt, dem liegt die Waffe neben der Hand im Gras: Sie steckt nicht im Boden und steht nicht hochkant.
func test_the_weapon_of_the_fallen_lies_flat() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var fallen: Dictionary[String, Figure] = {}
	for id: String in units:
		if units[id].has("weapon"):
			fallen[id] = auto_free(Figure.create(units[id]["model"], 1.7, Color.WHITE))
			add_child(fallen[id])
			fallen[id].hold(units[id]["weapon"], units[id].has("ranged"))
			fallen[id].collapse("die")
	await get_tree().create_timer(2.0).timeout
	for id: String in fallen:
		var box: AABB = fallen[id]._weapon.global_transform * Models.bounds_of(fallen[id]._weapon)
		assert_float(box.position.y).override_failure_message("%s: Waffe steckt %.2f tief im Boden" % [id, -box.position.y]).is_greater(-0.25)
		assert_float(box.end.y).override_failure_message("%s: Waffe ragt %.2f hoch" % [id, box.end.y]).is_less(0.35)


func test_folk_colour_is_shared_but_never_mixed_up() -> void:
	var cloth := func(color: Color) -> ShaderMaterial:
		var figure: Figure = auto_free(Figure.create("gatherer", 1.7, color))
		return (figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0)
	assert_that(cloth.call(Color.RED).get_shader_parameter("cloth")).is_equal(Color.RED)
	assert_that(cloth.call(Color.BLUE).get_shader_parameter("cloth")).is_equal(Color.BLUE)
	assert_object(cloth.call(Color.RED)).is_same(cloth.call(Color.RED))  # sonst hat jede der 200 Einheiten eine eigene Oberfläche


## Woran man ein Volk am Umriss erkennt, hängt am Körper und macht alles mit. Es kostet ein Netz je Figur (eins mehr, wenn auch der Kopf etwas trägt,
## denn eine Haube dreht sich mit ihm, und beim Anführer noch die Arme), und alle Teile eines Volks teilen sich eine Oberfläche. Der Körper und seine Größe bleiben, wie sie sind.
func test_a_nation_wears_its_part_on_the_body() -> void:
	var meshes := func(figure: Figure) -> Array: return figure.find_children("*", "MeshInstance3D", true, false)
	var plain: Figure = auto_free(Figure.create("gatherer", 1.7, Color.RED))
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	for id: String in nations:
		var skins: Dictionary[Material, bool] = {}
		for part: String in nations[id]["people"].values():
			var figure: Figure = auto_free(Figure.create("gatherer", 1.7, Color.RED, part))
			var worn: Array = meshes.call(figure).filter(func(mesh: Node) -> bool: return mesh.get_parent().name == mesh.name)
			assert_int(worn.size()).override_failure_message("%s hängt an keinem Gelenk" % part).is_between(1, 3 if part.ends_with("_lord") else 2)
			assert_int(meshes.call(figure).size()).is_equal(meshes.call(plain).size() + worn.size())
			assert_that(figure.get_child(0).transform).is_equal(plain.get_child(0).transform)
			figure._since_flash = 0.0
			figure._cover()
			for mesh: MeshInstance3D in worn:
				assert_that(mesh.material_override.get_shader_parameter("cloth")).is_equal(Color.RED)
				skins[mesh.material_override] = true
				assert_object(mesh.material_overlay).is_same(Figure.white)  # ein Treffer lässt auch das Teil aufleuchten
		assert_int(skins.size()).override_failure_message("%s: %d Oberflächen" % [id, skins.size()]).is_equal(1)


## Das rote Dreieck steht über allem, was einer auf dem Kopf trägt, auch über der hohen Haube der Köhlerleute. Seine Spitze reicht 0,3 unter den Balken (health_bar.gdshader).
func test_the_mark_of_a_foe_stands_above_the_hat() -> void:
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in nations:
		var village := Village.new(5)
		village.nation = nations[id]
		for unit: String in units:
			var walker: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
			add_child(walker)
			walker.unit_id = unit
			walker.setup(units[unit], "", null, village)
			var worn: String = nations[id]["people"].get(unit, nations[id]["people"]["default"])
			var bare: Figure = auto_free(Figure.create(units[unit]["model"], units[unit].get("height", Walker.BODY_HEIGHT), Color.WHITE, worn))  # ohne Waffe
			var gap: float = walker._health_bar.position.y - 0.3 - Models.bounds_of(bare).end.y
			assert_float(gap).override_failure_message("%s, %s: %.2f" % [id, unit, gap]).is_between(0.0, 0.1)


## Aus der Nähe sieht man einen Feind auch am Gesicht: Wer das Zeichen eines fremden Volks trägt, bekommt den grimmigen Kopf seiner Figur. Unsere Leute behalten ihr freundliches.
func test_only_foes_look_grim() -> void:
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		var model: String = units[id]["model"]
		var picture := func(worn: String) -> String:
			var figure: Figure = auto_free(Figure.create(model, 1.7, Color.WHITE, worn))
			return ((figure.find_child("head", true, false) as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("picture").resource_path
		assert_str(picture.call("")).is_equal(Figure.MODEL_DIR + model + ".png")
		assert_str(picture.call(nations[GameSession.DEFAULT_NATION]["people"]["default"])).is_equal(Figure.FOE_DIR + model + ".png")
		assert_str(picture.call(nations["falcon"]["people"]["default"])).is_equal(Figure.FOE_DIR + "falcon/" + model + ".png")  # ohne Kriegsbemalung


## Freund und Feind erkennt man an der Kleidung: Jede Einheit trägt genug Volksfarbe, aber niemand ist ganz eingefärbt (Haut, Haar und Leder bleiben).
## Klassen gibt es nur als eigene Spielfigur, ihnen genügt eine Schärpe. Gemessen wird das Bild, nicht die Figur: Der rechte Arm der Klassen ist doppelt so dicht gemalt und nimmt allem anderen Platz.
## Unter 0,2 darf der Alpha-Kanal nicht fallen, sonst übermalt Godot die Stelle beim Einlesen.
func test_everybody_wears_the_folk_colour() -> void:
	for id: String in _models():
		var figure: Figure = auto_free(Figure.create(_models()[id], 1.7, Color.WHITE))
		var skin := (figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0) as ShaderMaterial
		var picture: Image = (skin.get_shader_parameter("picture") as Texture2D).get_image()
		var dyed: int = 0
		var lowest: float = 1.0
		for y: int in range(0, picture.get_height(), 4):
			for x: int in range(0, picture.get_width(), 4):
				var alpha: float = picture.get_pixel(x, y).a
				dyed += int(alpha < 0.5)
				lowest = minf(lowest, alpha)
		var share: float = 16.0 * dyed / (picture.get_width() * picture.get_height())
		assert_float(share).override_failure_message("%s trägt auf %.0f %% des Bilds Volksfarbe" % [id, share * 100.0]).is_between(0.08 if id.begins_with("Einheit") else 0.02, 0.6)
		assert_float(lowest).override_failure_message("%s: Alpha %.2f" % [id, lowest]).is_greater(0.19)


## In der Karte sieht man von einem Soldaten fast nur den Kopf. Senkrecht von oben ist er bei jeder Einheit, eigen oder fremd, mindestens zur Hälfte Volksfarbe: Blankes Blech ist bei Freund und Feind gleich grau.
func test_from_above_every_head_shows_the_folk_colour() -> void:
	var nations: Dictionary = GameData.load_json(GameData.AI_PATH)["nations"]
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for folk: String in [""] + nations.keys():
		for unit: String in units:
			var people: Dictionary = nations[folk]["people"] if folk != "" else {}
			var figure: Figure = auto_free(Figure.create(units[unit]["model"], 1.7, Color.WHITE, people.get(unit, people.get("default", ""))))
			add_child(figure)
			var share: float = _dyed_from_above(figure.find_child("head", true, false) as MeshInstance3D)
			assert_float(share).override_failure_message("%s, %s: von oben %.0f %% Volksfarbe" % [folk, unit, share * 100.0]).is_greater_equal(0.5)


## Anteil der gefärbten Fläche, wenn man senkrecht auf dieses Teil und alles schaut, was daran hängt: ein kleines Bild aus der jeweils höchsten Stelle.
func _dyed_from_above(part: MeshInstance3D) -> float:
	const CELL: float = 0.02
	var top: Dictionary[Vector2i, float] = {}
	var dyed: Dictionary[Vector2i, bool] = {}
	for mesh: MeshInstance3D in [part] + part.find_children("*", "MeshInstance3D", true, false):
		var picture: Image = ((mesh.material_override as ShaderMaterial).get_shader_parameter("picture") as Texture2D).get_image()
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = mesh.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var spots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, indices.size(), 3):
			var a: Vector3 = corners[indices[i]]
			var b: Vector3 = corners[indices[i + 1]]
			var c: Vector3 = corners[indices[i + 2]]
			var flat := Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
			for x: int in range(ceili(flat.position.x / CELL), floori(flat.end.x / CELL) + 1):
				for z: int in range(ceili(flat.position.y / CELL), floori(flat.end.y / CELL) + 1):
					var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x * CELL, 10.0, z * CELL), Vector3.DOWN, a, b, c)
					if hit == null or (hit as Vector3).y <= top.get(Vector2i(x, z), -INF):
						continue
					top[Vector2i(x, z)] = (hit as Vector3).y
					var weight: Vector3 = Geometry3D.get_triangle_barycentric_coords(hit, a, b, c)
					var spot: Vector2 = spots[indices[i]] * weight.x + spots[indices[i + 1]] * weight.y + spots[indices[i + 2]] * weight.z
					dyed[Vector2i(x, z)] = picture.get_pixelv(Vector2i(spot * Vector2(picture.get_size() - Vector2i.ONE))).a < 0.6
	return float(dyed.values().count(true)) / maxi(1, dyed.size())


## Name -> Modell aller Einheiten und Klassen; getrennt benannt, weil es den Schützen als Einheit und als Klasse gibt.
func _models() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		result["Einheit " + id] = units[id]["model"]
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	for id: String in classes:
		result["Klasse " + id] = classes[id]["model"]
	return result


func test_every_model_in_the_data_exists() -> void:
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	var wanted: Dictionary = {"Figur": GameData.load_json(GameData.PLAYER_PATH)}
	wanted.merge(units)
	for id: String in wanted:
		var model := String(wanted[id].get("model", ""))
		if model != "":
			assert_bool(ResourceLoader.exists(Figure.MODEL_DIR + model + ".glb")).override_failure_message(
				"Modell '%s' von '%s' fehlt in assets/units/" % [model, id]).is_true()


## Groß im Bild bewegt sich jede Figur in jedem Bild; wo man es nicht sieht, wird gespart.
func test_only_figures_big_in_the_picture_move_in_every_frame() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	var figure: Node3D = auto_free(Node3D.new())
	add_child(figure)
	for case: Array in [[-5.0, false, 0], [-5.0, true, 1], [-45.0, false, 2], [5.0, false, 2], [-500.0, true, Figure.MOST_PAUSES]]:
		figure.position = Vector3(0.0, -1.0, case[0])  # -Z: vor der Kamera
		assert_int(Figure.pauses(figure, camera, case[1])).override_failure_message(str(case)).is_equal(case[2])


## Wer im Gehen zuschlägt oder im Stehen zaubert: Der Arm kommt von oben herunter und tut danach wieder, was er sonst täte.
func test_the_arm_strikes_whatever_the_legs_do() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.7, Color.WHITE))
	add_child(figure)
	figure.set_process(false)
	var arm := figure.find_child("arm-right", true, false) as Node3D
	for move: String in ["walk", "idle"]:
		figure.play(move)
		figure._process(0.3)
		figure.swing()
		var height: Array[float] = []  # der Hand über (+) oder unter (-) der Schulter
		for seconds: float in [0.02, 0.1, 0.2]:
			figure._process(seconds)
			height.append((arm.basis.orthonormalized() * Vector3.DOWN).y)
		assert_array([height[0] > 0.6, height[1] < height[0], height[2] < -0.6]).override_failure_message("%s: %s" % [move, height]).is_equal([true, true, true])


func test_figure_stands_straight_again_after_walking() -> void:
	# Jede Bewegung muss alle Körperteile führen, sonst bleiben z. B. die Beine im Schritt stehen.
	var figure: Figure = auto_free(Figure.create("gatherer", 1.7, Color.WHITE))
	add_child(figure)
	figure._animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var leg := figure.find_child("leg-left", true, false) as Node3D
	var straight: Quaternion = leg.quaternion
	figure.play("walk")
	for frame: int in 3:
		figure._animations.advance(0.05)
	assert_float(rad_to_deg(leg.quaternion.angle_to(straight))).is_greater(20.0)  # mitten im Schritt
	figure.play("idle")
	for frame: int in 8:
		figure._animations.advance(0.05)
	assert_float(rad_to_deg(leg.quaternion.angle_to(straight))).is_less(1.0)
