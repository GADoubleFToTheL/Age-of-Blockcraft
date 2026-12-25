extends GdUnitTestSuite
## Werkzeug und Waffen in der Hand: Modelle, Anschlag, Mündungsfeuer.


func _items() -> Dictionary:
	return GameData.load_json(GameData.ITEMS_PATH)


func test_every_tool_and_weapon_has_a_model() -> void:
	var items: Dictionary = _items()
	for id: String in items:
		var equipment: Dictionary = items[id].get("equipment", {})
		if String(equipment.get("slot", "")) in ["tool", "weapon"]:
			assert_str(String(equipment.get("model", ""))).is_equal(id)  # jede Stufe hat ihre eigene Form, dieselbe wie auf ihrem Bild
			assert_object(auto_free(Models.weapon(id))).override_failure_message("'%s' hat kein Modell" % id).is_not_null()
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		if units[id].has("weapon"):
			assert_bool(ResourceLoader.exists(Models.WEAPON_DIR + String(units[id]["weapon"]) + ".glb")).override_failure_message(
				"Waffe von '%s' fehlt" % id).is_true()


func test_figure_swaps_the_model_only_for_another_one() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	figure.hold("iron_sword")
	var first: Node3D = figure._weapon
	figure.hold("iron_sword")
	assert_object(figure._weapon).is_same(first)
	figure.hold("bronze_sword")
	assert_object(figure._weapon).is_not_same(first)
	assert_bool(first.is_queued_for_deletion()).is_true()


## Beim Laufen schwingen die Arme, in der Luft stehen sie ab; mit Schusswaffe bleibt der rechte oben, mit Werkzeug schwingt er mit.
func test_gun_stays_up_while_walking() -> void:
	var figure: Figure = auto_free(Figure.create("gatherer", 1.8, Color.WHITE))
	add_child(figure)
	figure._animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for gun: bool in [true, false]:
		figure.hold("machine_gun" if gun else "iron_axe", gun)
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
	assert_int(gun.get_child_count()).is_equal(2)  # Feuer und sein Licht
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
	assert_int(gun.get_child_count()).is_equal(2)  # die Waffe ist gerade nicht zu sehen (z. B. Ich-Sicht von außen)


## Mehr als drei Blitze in der Sekunde machen manche Menschen krank. Das Feuer sieht man bei jedem Schuss, sein Licht auf den Wänden brennt
## bei Dauerfeuer gleichmäßig durch und geht danach aus.
func test_continuous_fire_lights_the_walls_steadily() -> void:
	var pauses: Array[float] = []
	var items: Dictionary = _items()
	for id: String in items:
		var ranged: Dictionary = items[id].get("equipment", {}).get("ranged", {})
		if ranged.get("flash", 0.0) > 0.0:
			pauses.append(ranged["cooldown"])
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		if units[id].get("ranged", {}).has("flash"):
			pauses.append(units[id]["attack_cooldown"])
	assert_int(pauses.filter(func(pause: float) -> bool: return pause < 1.0 / 3.0).size()).is_equal(2)  # Maschinengewehr, in der eigenen Hand und beim Schützen
	for pause: float in pauses:
		var gun: Node3D = auto_free(Node3D.new())
		add_child(gun)
		var shots: int = 0
		var bright: Array[float] = []
		for step: int in 120:
			if step >= shots * pause * 60.0:
				MuzzleFlash.fire(gun, Vector3.FORWARD, 0.5)
				shots += 1
			var lights: Array[Node] = gun.find_children("*", "OmniLight3D", true, false).filter(func(light: Node) -> bool: return not light.is_queued_for_deletion())
			assert_int(lights.size()).is_less_equal(1)
			bright.append(0.0 if lights.is_empty() else (lights[0] as Light3D).light_energy)
			for light: Node in lights:
				light._process(1.0 / 60.0)
				if light.is_queued_for_deletion():
					light.free()
		assert_int(gun.find_children("*", "MuzzleFlash", true, false).size()).is_equal(shots)
		var flashes: int = 0
		for step: int in range(ceili(pause * 60.0) + 1, 120):  # ab dem zweiten Schuss
			flashes += int(bright[step] > bright[step - 1])
		assert_int(flashes).override_failure_message("Pause %.2f s: %d Blitze in 2 s" % [pause, flashes]).is_less_equal(6 if pause >= 1.0 / 3.0 else 0)
		if pause < 1.0 / 3.0:
			assert_float(bright[-1]).is_equal_approx(MuzzleFlash.LIGHT, 0.001)
			var shine: MuzzleFlash.Shine = gun.get_node("Shine")
			for step: int in 40:
				shine._process(1.0 / 60.0)
			assert_bool(shine.is_queued_for_deletion()).is_true()


func test_every_firearm_has_a_flash() -> void:
	var items: Dictionary = _items()
	for id: String in items:
		var ranged: Dictionary = items[id].get("equipment", {}).get("ranged", {})
		if not ranged.is_empty():
			assert_bool(ranged.get("flash", 0.0) > 0.0).override_failure_message("'%s'" % id).is_equal(ranged["ammo"] != "arrow")  # Bogen und Armbrust haben keins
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
			var picture: Texture2D = (held.mesh.surface_get_material(surface) as ShaderMaterial).get_shader_parameter("painting")
			shown.append("nichts" if picture == null else picture.resource_path)
		var wanted: Array[String] = ["%s%s.png" % [ItemSlot.ICON_DIR, items[id]["icon"]]]
		if items[id].has("places_block") and not blocks[items[id]["places_block"]].has("material"):  # Glas zeigt sein Bild, der Würfel wäre einfarbig
			wanted.assign(BlockLibrary.faces_of(blocks[items[id]["places_block"]]).map(
				func(tile_name: String) -> String: return BlockLibrary.TILE_DIR + tile_name + ".png"))
			wanted = [wanted[0], wanted[2], wanted[1], wanted[1], wanted[1], wanted[1]]  # oben, unten, vier Seiten
		assert_array(shown).override_failure_message("'%s' zeigt in der Hand %s" % [id, shown]).is_equal(wanted)


## Was kein Modell hat, zeigt sein Bild. Dort, wo die Faust es hält, ist nirgends Luft dazwischen, auch nicht unter einem quer liegenden Stock.
func test_pictures_rest_in_the_fist() -> void:
	var items: Dictionary = _items()
	var seen: int = 0
	for id: String in items:
		if items[id].has("places_block") or items[id].get("equipment", {}).has("model"):
			continue
		var held: Node3D = auto_free(HeldItem.create(items[id], {}))
		var picture: Image = (load("res://assets/%s.png" % items[id]["icon"]) as Texture2D).get_image()
		var lowest: int = 0
		for y: int in picture.get_height():
			for x: int in range(picture.get_width() / 2, picture.get_width() * 7 / 10):
				lowest = y + 1 if picture.get_pixel(x, y).a > 0.0 else lowest
		var foot: Vector3 = held.transform * (Vector3(0.1, 0.5 - float(lowest) / picture.get_height(), 0.0) * HeldItem.PICTURE_SIZE)
		assert_float(foot.y).override_failure_message("'%s' schwebt: %.3f" % [id, foot.y]).is_equal_approx(HeldItem.PLACE.y - HeldItem.PICTURE_SIZE / 2.0, 0.005)
		seen += 1
	assert_int(seen).is_greater(15)


## Alles in der Hand sieht aus wie die Welt ringsum: nachts grauer, im Stollen dunkel, und in der Ich-Sicht steckt es nie in einer Wand.
func test_everything_in_the_hand_looks_like_the_world_around() -> void:
	var items: Dictionary = _items()
	var units: Dictionary = GameData.load_json(GameData.UNITS_PATH)
	for id: String in units:
		if units[id].has("weapon"):
			items[id] = {"equipment": {"model": units[id]["weapon"]}}
	var flames: int = 0
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for id: String in items:
		var model: String = items[id].get("equipment", {}).get("model", "")
		for near: bool in [false, true]:
			if model.is_empty() and not near:
				continue  # was kein Modell hat, sieht man nur in der Ich-Sicht
			var held: Node3D = auto_free(HeldItem.create(items[id], blocks) if model.is_empty() else Models.weapon(model))
			if near and not model.is_empty():
				Models.show_in_front(held)
			for mesh: MeshInstance3D in ([held] if held is MeshInstance3D else []) + held.find_children("*", "MeshInstance3D", true, false):
				for surface: int in mesh.mesh.get_surface_count():
					var shader: Shader = (mesh.get_active_material(surface) as ShaderMaterial).shader
					assert_bool(shader.code.contains("Z_CLIP_SCALE")).override_failure_message("'%s' steckt in der Wand" % id).is_equal(near)
					if shader == Models.near(Models.FLAME_SHADER):  # nur eine Flamme leuchtet von selbst
						flames += 1
						continue
					assert_bool(shader.code.contains("ALBEDO = by_night(")).override_failure_message("'%s' ist nachts zu bunt" % id).is_true()
					assert_bool(Array(shader.code.split("\n")).any(func(line: String) -> bool: return line.contains("AO = ") and line.contains("skylight("))).override_failure_message(
						"'%s' leuchtet im Dunkeln" % id).is_true()
	assert_int(flames).is_equal(1)  # die der Fackel: ohne Models.FLAME bliebe sie starr
