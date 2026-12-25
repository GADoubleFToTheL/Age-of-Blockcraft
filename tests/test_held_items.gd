extends GdUnitTestSuite
## Werkzeug und Waffen in der Hand: Modelle, Farbe von Klinge und Kopf, Mündungsfeuer.


func _items() -> Dictionary:
	return GameData.load_json(GameData.ITEMS_PATH)


## Farbe eines Materials im Modell; null, wenn es keins mit diesem Namen hat.
func _color_of(model: Node3D, material_name: String) -> Variant:
	for mesh: MeshInstance3D in ([model] if model is MeshInstance3D else []) + model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material.resource_name == material_name:
				return material.albedo_color
	return null


func test_every_tool_and_weapon_has_a_model() -> void:
	var items: Dictionary = _items()
	for id: String in items:
		var equipment: Dictionary = items[id].get("equipment", {})
		if String(equipment.get("slot", "")) in ["tool", "weapon"]:
			var model: Node3D = Models.weapon(String(equipment.get("model", "")), Color.html(String(items[id]["color"])))
			assert_object(model).override_failure_message("'%s' hat kein Modell" % id).is_not_null()
			if not equipment.has("ranged"):
				assert_that(_color_of(model, Models.HEAD)).override_failure_message("Kopf von '%s' hat die falsche Farbe" % id) \
					.is_equal(Color.html(String(items[id]["color"])))
			model.free()
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		if units[id].has("weapon"):
			assert_bool(ResourceLoader.exists(Models.WEAPON_DIR + String(units[id]["weapon"]) + ".glb")).override_failure_message(
				"Waffe von '%s' fehlt" % id).is_true()


## Gefärbt wird nur der Kopf und nur dieses eine Stück.
func test_color_changes_only_the_head_of_this_one() -> void:
	var red: Node3D = auto_free(Models.weapon("axe", Color.RED))
	var plain: Node3D = auto_free(Models.weapon("axe"))
	assert_that(_color_of(red, Models.HEAD)).is_equal(Color.RED)
	assert_that(_color_of(plain, Models.HEAD)).is_not_equal(Color.RED)
	assert_that(_color_of(red, "handle")).is_equal(_color_of(plain, "handle"))


func test_figure_swaps_the_model_when_only_the_color_changes() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	figure.hold("sword", Color.RED)
	var first: Node3D = figure._weapon
	figure.hold("sword", Color.RED)
	assert_object(figure._weapon).is_same(first)
	figure.hold("sword", Color.BLUE)
	assert_that(_color_of(figure._weapon, Models.HEAD)).is_equal(Color.BLUE)


## Beim Laufen schwingen die Arme, in der Luft stehen sie ab; mit Schusswaffe bleibt der rechte oben, mit Werkzeug schwingt er mit.
func test_gun_stays_up_while_walking() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	add_child(figure)
	figure._animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for gun: bool in [true, false]:
		figure.hold("machine_gun" if gun else "axe", Color.TRANSPARENT, gun)
		for move: String in ["walk", "jump", "fall"]:
			figure.play(move)
			var lowest: float = 0.0
			for frame: int in 20:
				figure._animations.advance(0.05)
				lowest = minf(lowest, (-figure._weapon.global_basis.z).normalized().y)
			if gun:
				assert_float(lowest).override_failure_message("Lauf zeigt nach unten: " + move).is_greater(-0.1 if move == "walk" else -0.2)  # in der Luft beugt sie sich vor
			elif move == "walk":
				assert_float(lowest).is_less(-0.8)


func test_muzzle_is_the_front_end_of_the_barrel() -> void:
	for gun: String in ["pistol", "machine_gun", "rocket_launcher"]:
		var model: Node3D = auto_free(Models.weapon(gun))
		var box: AABB = Models.bounds_of(model)
		var muzzle: Vector3 = Models.muzzle_of(model)
		assert_float(muzzle.z).is_equal_approx(box.position.z, 0.011)
		assert_float(muzzle.y).is_greater(box.get_center().y)  # der Lauf liegt über dem Griff
		assert_float(absf(muzzle.x)).is_less(0.02)


## Kurz zu sehen, in Blöcken gemessen gleich groß, und danach ist nichts mehr davon da.
func test_flash_shows_for_a_moment() -> void:
	var gun: Node3D = auto_free(Node3D.new())
	add_child(gun)
	gun.scale = Vector3.ONE * 2.0
	MuzzleFlash.fire(gun, Vector3.FORWARD, 0.0)  # keine Größe angegeben: Bogen
	assert_int(gun.get_child_count()).is_equal(0)
	MuzzleFlash.fire(gun, Vector3.FORWARD, 0.5)
	assert_int(gun.get_child_count()).is_equal(1)
	var flash: MuzzleFlash = gun.get_child(0)
	assert_that(flash.position).is_equal(Vector3.FORWARD)
	for tongue: int in [1, 2]:
		assert_vector((flash.get_child(tongue) as Node3D).basis.y).is_equal_approx(Vector3.FORWARD, Vector3.ONE * 0.001)  # nach vorn, nicht quer
	assert_float(flash.global_basis.get_scale().x).is_equal_approx(1.0, 0.001)
	flash._process(10.0)
	assert_bool(flash.is_queued_for_deletion()).is_false()  # auch bei einem Ruckler mindestens ein Bild lang
	flash._process(10.0)
	assert_bool(flash.is_queued_for_deletion()).is_true()
	gun.visible = false
	MuzzleFlash.fire(gun, Vector3.FORWARD, 0.5)
	assert_int(gun.get_child_count()).is_equal(1)  # die Waffe ist gerade nicht zu sehen (z. B. Ich-Sicht von außen)


func test_every_firearm_has_a_flash() -> void:
	var items: Dictionary = _items()
	for id: String in items:
		var ranged: Dictionary = items[id].get("equipment", {}).get("ranged", {})
		if not ranged.is_empty():
			assert_bool(ranged.has("flash")).override_failure_message("'%s'" % id).is_equal(ranged["ammo"] != "arrow")  # Bögen haben keins
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in ["pistoleer", "machine_gunner", "rocketeer"]:
		assert_float(float(units[id]["ranged"].get("flash", 0.0))).is_greater(0.0)


## In der Hand sieht ein Block aus wie in der Welt, alles andere wie sein Bild im Inventar. Nichts ist ein einfarbiger Klotz.
func test_everything_without_a_model_shows_its_pictures() -> void:
	var items: Dictionary = _items()
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for id: String in items:
		if items[id].get("equipment", {}).has("model") or blocks.get(items[id].get("places_block", ""), {}).has("model"):
			continue
		var held: MeshInstance3D = auto_free(HeldItem.create(items[id], blocks))
		var shown: Array[String] = []
		for surface: int in held.mesh.get_surface_count():
			var picture: Texture2D = (held.mesh.surface_get_material(surface) as StandardMaterial3D).albedo_texture
			shown.append("nichts" if picture == null else picture.resource_path)
		var wanted: Array[String] = ["%s%s.png" % [ItemSlot.ICON_DIR, items[id]["icon"]]]
		if items[id].has("places_block"):
			wanted.assign(BlockLibrary.faces_of(blocks[items[id]["places_block"]]).map(
				func(tile_name: String) -> String: return BlockLibrary.TILE_DIR + tile_name + ".png"))
			wanted = [wanted[0], wanted[2], wanted[1], wanted[1], wanted[1], wanted[1]]  # oben, unten, vier Seiten
		assert_array(shown).override_failure_message("'%s' zeigt in der Hand %s" % [id, shown]).is_equal(wanted)


## Unter der Erde leuchtet nichts aus der Hand heraus: Alles darin teilt sich das Licht, das an der Kamera ankommt (Models.set_shade).
func test_everything_in_the_hand_is_dark_underground() -> void:
	var items: Dictionary = _items()
	var flames: int = 0
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for id: String in items:
		var model: String = items[id].get("equipment", {}).get("model", "")
		var held: Node3D = auto_free(HeldItem.create(items[id], blocks) if model.is_empty() else Models.weapon(model, Color.html(items[id]["color"])))
		for mesh: MeshInstance3D in ([held] if held is MeshInstance3D else []) + held.find_children("*", "MeshInstance3D", true, false):
			for surface: int in mesh.mesh.get_surface_count():
				if mesh.get_active_material(surface) is ShaderMaterial:  # nur eine Flamme leuchtet von selbst
					assert_object((mesh.get_active_material(surface) as ShaderMaterial).shader).is_same(Models.FLAME_SHADER)
					flames += 1
					continue
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				assert_bool(material.ao_enabled and material.ao_texture == Models._shade).override_failure_message("'%s' leuchtet im Dunkeln" % id).is_true()
	assert_int(flames).is_equal(1)  # die der Fackel: ohne Models.FLAME bliebe sie starr
