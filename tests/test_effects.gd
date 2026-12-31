extends GdUnitTestSuite
## Alles Kurzlebige (Effects): Getroffene blitzen und zucken, Besiegte fallen um, Splitter fliegen, Explosionen, steckende Pfeile, der Bildrand der Figur.

const CellWorld = preload("res://tests/test_firearms.gd").CellWorld
const SOLDIER: Dictionary = {"health": 10.0, "damage": 1.0, "model": "swordsman", "weapon": "iron_sword"}
const STONE: Dictionary = {"color": "#938e88"}

var _world: CellWorld
var _effects: Effects


func before_test() -> void:
	_world = CellWorld.new(auto_free(VoxelTerrain.new()), {})
	_effects = auto_free(Effects.new())
	add_child(_effects)
	_effects.set_process(false)  # die Zeit läuft nur, wenn der Test sie vorstellt
	_effects.setup(_world)


func _figure(at: Vector3 = Vector3.ZERO, turn: float = 0.0) -> Figure:
	var figure: Figure = auto_free(Figure.create("swordsman", 1.7, Color.WHITE))
	add_child(figure)
	figure.set_process(false)
	figure.position = at
	figure.rotation.y = turn
	return figure


func _meshes(figure: Node) -> Array[Node]:
	return figure.find_children("*", "MeshInstance3D", true, false)


func _shines(figure: Figure) -> bool:
	return _meshes(figure).all(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == Figure.white)


## Alle Besiegten; neben ihnen hängen dort auch die Vorräte und das Licht.
func _lying() -> Array[Node]:
	return _effects.get_children().filter(func(child: Node) -> bool: return child is Figure)


## Wer besiegt ist, zählt im selben Bild nirgends mehr mit. Zurück bleibt nur ein Bild von ihm.
func test_the_defeated_leave_only_a_picture() -> void:
	_lay_ground()
	var village := Village.new(2)
	for id: String in ["soldat", "anfuehrer"]:
		var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
		add_child(unit)
		unit.global_position = Vector3(0.5, 0.0, 0.5)
		unit.setup(SOLDIER, "", null, village)
		if id == "soldat":
			village.units.append(unit)
		else:
			village.leader = unit
		unit.take_damage(99.0)
		assert_array(village.units).is_empty()
		assert_object(village.leader).is_null()
		assert_bool(Combat.is_alive(unit)).is_false()
		assert_object(unit._figure).is_null()
	assert_int(_lying().size()).is_equal(2)
	for figure: Figure in _lying():
		assert_array(figure.find_children("*", "CollisionObject3D", true, false)).is_empty()
		assert_str(figure._shown).is_equal("die")
		assert_vector(figure.global_position).is_equal_approx(Vector3(0.5, 0.0, 0.5), Vector3.ONE * 0.001)
		assert_bool(_shines(figure)).is_true()  # auch der letzte Treffer blitzt
	_effects._process(1.0)
	for figure: Figure in _lying():
		assert_bool(_meshes(figure).all(func(mesh: MeshInstance3D) -> bool: return mesh.transparency == 0.0)).is_true()
	_effects._process(1.1)
	for figure: Figure in _lying():
		assert_bool(_meshes(figure).all(func(mesh: MeshInstance3D) -> bool: return mesh.transparency > 0.4)).is_true()
	_effects._process(0.4)
	await get_tree().process_frame
	assert_array(_lying()).is_empty()


## Ebener Boden, auf dem ein Besiegter in jede Richtung fallen kann.
func _lay_ground() -> void:
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			_world.solid[Vector3i(x, -1, z)] = "grass"


## Er liegt nie in einer Wand oder einem Haus und ragt nie über eine Kante: Er fällt nach hinten, sonst zur Seite, zuletzt nach vorn.
## Ist nirgends Platz, sinkt er in sich zusammen.
func test_the_defeated_fall_where_there_is_room() -> void:
	var house: StaticBody3D = auto_free(StaticBody3D.new())
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	house.add_child(box)
	add_child(house)
	for turn: float in [0.0, PI / 2.0, PI]:
		var back := Vector3i(Vector3.BACK.rotated(Vector3.UP, turn).round())
		var right := Vector3i(Vector3.RIGHT.rotated(Vector3.UP, turn).round())
		for case: Array in [["frei", back], ["Wand", right], ["Kante", right], ["Haus", right], ["Ecke", -right], ["Gang", -back], ["Schacht", Vector3i.ZERO]]:
			_world.solid.clear()
			_lay_ground()
			house.position = Vector3(back) + Vector3(0.5, 0.5, 0.5) if case[0] == "Haus" else Vector3(0, 50, 0)
			var walls: Array = {"Wand": [back], "Ecke": [back, right], "Gang": [back, right, -right], "Schacht": [back, right, -right, -back]}.get(case[0], [])
			for wall: Vector3i in walls:
				_world.solid[wall] = "stone"
			if case[0] == "Kante":
				_world.solid.erase(back + Vector3i.DOWN)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var figure: Figure = _figure(Vector3(0.5, 0.0, 0.5), turn)
			Effects.fall(figure)
			for tween: Tween in get_tree().get_processed_tweens():
				tween.custom_step(1.0)  # gleich fertig gedreht. Mit einer Wartezeit hinge der Test davon ab, wie voll der Rechner ist
			figure._animations.advance(2.0)
			var head: Vector3 = (figure.find_child("head", true, false) as Node3D).global_position
			var name: String = "%s, Drehung %.1f: Kopf bei %s" % [case[0], turn, head]
			if case[1] == Vector3i.ZERO:
				assert_str(figure._shown).override_failure_message(name).is_equal("slump")
				assert_float(head.y).override_failure_message(name).is_between(0.4, 1.0)
				assert_float(Vector2(head.x - 0.5, head.z - 0.5).length()).override_failure_message(name).is_less(0.4)
			else:
				assert_str(figure._shown).override_failure_message(name).is_equal("die")
				assert_vector(head * Vector3(1, 0, 1)).override_failure_message(name).is_equal_approx(Vector3(0.5, 0, 0.5) + Vector3(case[1]) * 1.2, Vector3.ONE * 0.25)
			figure.free()
			_effects._fallen.clear()


## Wird der Boden unter ihm abgebaut, fällt er bis zum nächsten Block.
func test_the_defeated_fall_with_the_ground() -> void:
	_world.solid = {Vector3i(0, -1, 0): "grass", Vector3i(0, -4, 0): "stone"}
	var figure: Figure = _figure(Vector3(0.5, 0.0, 0.5))
	Effects.fall(figure)
	_effects._process(0.1)
	assert_float(figure.global_position.y).is_equal(0.0)
	_world.solid.erase(Vector3i(0, -1, 0))
	for i: int in 60:
		_effects._process(1.0 / 60.0)
	assert_float(figure.global_position.y).is_equal(-3.0)


## Wen eine Rakete besiegt, der liegt im Krater und steckt nicht in dessen Wand.
func test_the_defeated_lie_in_the_crater() -> void:
	var own := Village.new(1)
	var foe := Village.new(1)
	own.enemies = [foe]
	var stuck: Array[String] = []
	for x: float in [-1.0, -0.4, 0.0, 0.4, 1.0]:
		_lay_ground()
		for cell: Vector3i in _world.solid.keys():
			for deep: int in [1, 2, 3]:
				_world.solid[cell + Vector3i.DOWN * deep] = "dirt"
		var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
		add_child(unit)
		unit.global_position = Vector3(0.5 + x, 0.0, 0.5)
		unit.setup(SOLDIER, "", null, foe)
		foe.units.append(unit)
		Explosion.blast(Vector3(0.5, 0.0, 0.5), 99.0, {"crater": 1.6}, null, _world, own)
		var figure: Figure = _lying()[0]
		for tween: Tween in get_tree().get_processed_tweens():
			tween.custom_step(1.0)
		figure._animations.advance(2.0)
		for i: int in 60:
			_effects._process(1.0 / 60.0)
		for mesh: MeshInstance3D in _meshes(figure):
			var middle: Vector3 = mesh.global_transform * mesh.get_aabb().get_center()
			if mesh.name != "iron_sword" and _world.is_solid(Vector3i(middle.floor())):  # die Waffe darf in der Erde stecken
				stuck.append("Abstand %.1f: %s bei %.1v (%s)" % [x, mesh.name, middle, figure._shown])
		figure.free()
		_effects._fallen.clear()
	assert_array(stuck).is_empty()
	own.enemies.clear()


func test_only_so_many_lie_around() -> void:
	var figures: Array[Figure] = []
	for i: int in 40:
		figures.append(_figure())
		Effects.fall(figures[i])
	assert_int(figures.filter(func(figure: Figure) -> bool: return not figure.is_queued_for_deletion()).size()).is_equal(Effects.MOST_FALLEN)
	assert_bool(figures[15].is_queued_for_deletion()).is_true()
	assert_bool(figures[16].is_queued_for_deletion()).is_false()


## Höchstens dreimal in der Sekunde: Schneller blitzen darf nichts, davon werden manche Menschen krank.
func test_a_figure_flashes_alone_and_not_too_often() -> void:
	var figure: Figure = _figure()
	var twin: Figure = _figure()
	figure.glow(Color.BLUE, 5.0)
	var shine: Material = _meshes(figure)[0].material_overlay
	Effects.hit(figure, null)
	assert_bool(_shines(figure)).is_true()
	assert_bool(_shines(twin)).is_false()
	figure._process(0.11)
	assert_object(_meshes(figure)[0].material_overlay).is_same(shine)  # der Schein der Fähigkeit ist wieder da
	figure._process(0.09)
	Effects.hit(figure, null)  # nach 0,2 s: zu früh
	assert_bool(_shines(figure)).is_false()
	figure._process(0.16)
	Effects.hit(figure, null)
	assert_bool(_shines(figure)).is_true()


## Eine Fähigkeit lässt nur die Kanten leuchten, übermalt also niemanden, und ihr Schein vergeht wieder.
func test_the_glow_of_an_ability_fades() -> void:
	var figure: Figure = _figure()
	figure.glow(Color.GREEN, 0.8)
	var shine := _meshes(figure)[0].material_overlay as ShaderMaterial
	assert_object(shine.shader).is_same(Figure.GLOW)
	assert_bool(_meshes(figure).all(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == shine)).is_true()
	figure._fade.custom_step(0.55)  # 0,3 s ganz da, dann 0,5 s lang schwächer
	assert_float((shine.get_shader_parameter("paint") as Color).a).is_equal_approx(0.95 / 2.0, 0.02)
	figure._fade.custom_step(0.3)
	assert_bool(_meshes(figure).all(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == null)).is_true()


## Dicht vor den Augen zählen alle zusammen: höchstens dreimal in der Sekunde, und die eigenen Treffer gehen vor. Weiter weg leuchtet jeder.
func test_near_figures_share_three_flashes_a_second() -> void:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera(Vector3(0, 1, 3))
	var lit: Callable = func(attacker: Node3D, at := Vector3.ZERO) -> bool:
		var figure: Figure = _figure(at)
		Effects.hit(figure, attacker)
		return _shines(figure)
	assert_bool(lit.call(null)).is_true()
	assert_bool(lit.call(null, Vector3.RIGHT)).is_true()  # im selben Bild ist es ein Blitz
	_effects._process(0.2)
	assert_bool(lit.call(null)).is_false()
	assert_bool(lit.call(null, Vector3(0, 0, -9))).is_true()
	assert_bool(lit.call(player)).is_true()
	_effects._process(0.2)
	assert_bool(lit.call(player)).is_true()
	_effects._process(0.2)
	assert_bool(lit.call(player)).is_false()
	_effects._process(0.5)  # der erste ist jetzt über eine Sekunde her
	assert_bool(lit.call(null)).is_false()
	assert_bool(lit.call(player)).is_true()
	_effects._process(1.1)
	Effects.blast(Vector3(3, 0, 0), 3.0, Color.ORANGE)  # auch eine nahe Explosion zählt mit
	_effects._process(0.1)
	assert_bool(lit.call(null)).is_false()


## Sie kippt vom Angreifer weg, egal wohin sie schaut, und steht danach wieder genau so da wie vorher.
func test_a_hit_tips_the_figure_away_from_the_attacker() -> void:
	for turn: float in [0.0, 1.0, PI, -2.0]:
		var figure: Figure = _figure(Vector3(3, 0, 0), turn)
		var model := figure.get_child(0) as Node3D
		var rest: Transform3D = model.transform
		var attacker: Node3D = auto_free(Node3D.new())
		add_child(attacker)
		attacker.position = Vector3(3, 1, -4)
		var head: Vector3 = model.to_global(Vector3.UP * Figure.MODEL_HEIGHT)
		Effects.hit(figure, attacker)
		figure._process(0.02)
		var way: Vector3 = model.to_global(Vector3.UP * Figure.MODEL_HEIGHT) - head
		assert_float(way.z).is_greater(0.15)
		assert_float(absf(way.x)).is_less(0.001)
		figure._process(0.2)
		assert_that(model.transform).is_equal(rest)


func test_nothing_slides() -> void:
	assert_int(_effects.physics_interpolation_mode).is_equal(Node.PHYSICS_INTERPOLATION_MODE_OFF)


## Startbildschirm und die meisten Tests haben keine Welt.
func test_without_a_world_nothing_happens() -> void:
	remove_child(_effects)
	var figure: Figure = _figure()
	Effects.hit(figure, null)
	Effects.fall(figure)
	Effects.hit(null, null)
	Effects.fall(null)
	Effects.chips(AABB(Vector3.ZERO, Vector3.ONE), Vector3.UP, {}, 4)
	Effects.burst(Vector3i.ZERO, {})
	Effects.blast(Vector3.ZERO, 3.0, Color.ORANGE)
	Effects.trail(Vector3.ZERO)
	Effects.stick(figure)
	Effects.knock(AABB(Vector3.ZERO, Vector3.ONE), Vector3.UP)
	Effects.collapse(figure, AABB(Vector3.ZERO, Vector3.ONE))
	assert_bool(_shines(figure)).is_false()
	assert_object(figure.get_parent()).is_same(self)
	add_child(_effects)


## Zehn Treffer in einer Sekunde: Der Rand bleibt da, er blinkt nicht.
func test_the_edge_of_the_picture_does_not_blink() -> void:
	var edge: HurtEdge = auto_free(HurtEdge.new())
	add_child(edge)
	edge.set_process(false)
	assert_bool(edge._edge.visible).is_false()
	for i: int in 10:
		edge.strike()
		for frame: int in 6:
			edge._process(1.0 / 60.0)
			assert_bool(edge._edge.visible).is_true()
			assert_float(edge._edge.modulate.a).is_equal(1.0)
	var last: float = 1.0
	for frame: int in 40:
		edge._process(1.0 / 60.0)
		assert_bool(edge._edge.modulate.a <= last).is_true()
		last = edge._edge.modulate.a
	assert_bool(edge._edge.visible).is_false()
	for part: Control in edge.get_children():
		assert_int(part.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int(edge.layer).is_equal(0)  # unter der Anzeige


## Besiegt: Es bleibt schwarz, bis das Land am Lager gezeichnet ist, aber nie ewig. Nach dem Laden eines Spielstands ist nichts schwarz.
func test_the_black_waits_for_the_land_but_not_forever() -> void:
	var edge: HurtEdge = auto_free(HurtEdge.new())
	add_child(edge)
	assert_bool(edge.may_wake(0.02, false)).is_true()
	for round: int in 2:  # auch bei der nächsten Niederlage von vorn
		for drawn: bool in [true, false]:
			edge.darken()
			var seconds: float = 0.0
			while not edge.may_wake(0.02, drawn):
				seconds += 0.02
			assert_float(seconds).is_equal_approx(HurtEdge.SHORTEST if drawn else HurtEdge.LONGEST, 0.03)


func test_the_player_sees_that_it_was_hit() -> void:
	var player: Player = auto_free(load("res://scenes/player.tscn").instantiate())
	add_child(player)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.village = Village.new(5)
	player.inventory = Inventory.new({}, 3, 3)
	player._figure = _figure()
	player.health = 10.0
	player.take_damage(1.0)
	player._hurt._process(0.01)
	assert_bool(player._hurt._edge.visible).is_true()
	assert_bool(_shines(player._figure)).is_true()  # von außen gesehen
	player._figure._process(1.0)
	player.take_damage(100.0)
	player._hurt._process(0.01)
	assert_bool(player._hurt._edge.visible).is_false()
	assert_bool(player._hurt._dark.visible).is_true()  # bis der Boden am Lager geladen ist
	assert_bool(_shines(player._figure)).is_false()  # sie steht schon am Lager, dort traf sie niemand


func _camera(at: Vector3) -> Camera3D:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.position = at
	camera.make_current()
	return camera


func _hut(village: Village, as_site: bool) -> Building:
	var hut: Building = BuildMode.BUILDING_SCENE.instantiate()
	add_child(hut)
	hut.setup("hut", GameData.load_json(GameData.BUILDINGS_PATH)["hut"], Vector3i.ZERO, as_site, village)
	village.buildings.append(hut)
	return hut


## Ein Haus ist im selben Bild weg, ob zerstört oder abgerissen, fertig oder nicht. Was versinkt, ist nur noch sein Modell.
func test_a_house_sinks_into_its_dust() -> void:
	var village := Village.new(2)
	village.nation = GameData.load_json(GameData.AI_PATH)["nations"]["boar"]  # auch die Hauer auf dem Dach gehen ganz unter
	for way: String in ["destroyed", "site destroyed", "site torn down"]:
		var hut: Building = _hut(village, way != "destroyed")
		var model: Node3D = hut._model
		var stood: float = model.global_position.y
		_effects._next = [0, 0]
		if way == "site torn down":
			hut.demolish()
		else:
			hut.take_damage(1e6)
		assert_array(village.buildings).override_failure_message(way).is_empty()
		assert_bool(hut.is_queued_for_deletion()).is_true()
		assert_object(model.get_parent()).is_same(_effects)
		assert_array(model.find_children("*", "CollisionObject3D", true, false)).is_empty()
		assert_float(model.global_position.y).is_equal_approx(stood, 0.001)
		assert_array(_effects._next).is_equal([24, 24] as Array[int])
		for tween: Tween in get_tree().get_processed_tweens():
			tween.custom_step(Effects.SINKING - 0.01)
		assert_float(model.global_position.y).is_less(stood - Models.bounds_of(model).end.y + 0.1)  # gleich ist es ganz unter der Erde
		assert_bool(model.is_queued_for_deletion()).is_false()
		for tween: Tween in get_tree().get_processed_tweens():
			tween.custom_step(0.02)
		assert_bool(model.is_queued_for_deletion()).override_failure_message(way).is_true()


## Jeder Treffer, den man hört, staubt an der Seite, von der er kam.
func test_a_house_splinters_where_it_was_hit() -> void:
	_camera(Vector3(0, 2, 8))
	var hut: Building = auto_free(_hut(Village.new(2), false))
	hut.take_damage(1.0)
	assert_array(_effects._next).is_equal([0, 0] as Array[int])  # niemand hat geschlagen
	await get_tree().process_frame  # der Knoten der Töne hängt erst jetzt im Spiel
	OS.delay_msec(100)  # so lange schweigt der Ton nach dem ersten Schlag
	hut.take_damage(1.0, auto_free(_figure(Vector3(1.0, 0.0, 6.0))))
	assert_array(_effects._next).is_equal([3, 1] as Array[int])


## Ein Treffer hellt nur auf und übermalt nicht. Stern, Funken und Staub kommen auf der Seite des Angreifers, bei einer unsichtbaren Gestalt nichts.
func test_a_hit_brightens_and_throws_sparks() -> void:
	_camera(Vector3(0, 2, 8))
	assert_int(Figure.white.blend_mode).is_equal(BaseMaterial3D.BLEND_MODE_MUL)
	var figure: Figure = _figure()
	Effects.hit(figure, _figure(Vector3(0.0, 0.0, 2.0)))
	assert_array(_effects._next).is_equal([Effects.SPARKS, Effects.EMBERS + 2] as Array[int])
	figure.hide()
	Effects.hit(figure, null)
	assert_array(_effects._next).is_equal([Effects.SPARKS, Effects.EMBERS + 2] as Array[int])


## Wer mit der Klinge trifft, zieht kurz einen hellen Bogen nach, egal wie schnell er schlägt höchstens dreimal in der Sekunde. Die leere Hand zieht keinen.
func test_a_blade_that_hits_leaves_an_arc() -> void:
	var figure: Figure = _figure()
	var arcs: Callable = func() -> Array[Node]: return figure.find_children("*", "SwingArc", true, false)
	figure.slash()
	assert_array(arcs.call()).is_empty()
	figure.hold("iron_sword", false)
	figure.slash()
	figure.slash()
	assert_int(arcs.call().size()).is_equal(1)
	var arc: SwingArc = arcs.call()[0]
	figure.strike(Vector3.BACK)
	assert_object(arc.material_overlay).is_null()  # sonst leuchtete die ganze Fläche mit auf
	arc._process(SwingArc.SECONDS / 2.0)
	assert_bool(arc.visible).is_true()
	arc._process(SwingArc.SECONDS / 2.0)
	assert_bool(arc.visible).is_false()
	figure.slash()
	assert_int(arcs.call().size()).is_equal(1)
	arc._process(Figure.FLASH_PAUSE)
	assert_bool(arc.is_queued_for_deletion()).is_true()


## Ein Krater nimmt bis zu 65 Blöcke auf einmal weg. Es entsteht trotzdem kein Knoten und kein Teilchen mehr, als es geben darf.
func test_splinters_and_dust_come_from_one_fixed_store() -> void:
	_camera(Vector3(0, 2, 8))
	var nodes: int = _effects.get_child_count()
	for i: int in 500:
		Effects.burst(Vector3i.ZERO, STONE)
	_effects._process(0.01)
	assert_int(_effects._next[Effects.CHIP]).is_equal(Effects.MOST_BURSTS * 12)
	assert_int(_effects._next[Effects.PUFF]).is_equal(Effects.MOST_BURSTS * 2)
	assert_bool(_effects._shown.all(func(pool: Node3D) -> bool: return pool.visible)).is_true()
	for frame: int in 200:
		_effects._process(0.01)
		for i: int in 10:
			Effects.burst(Vector3i.ZERO, STONE)
	assert_int(_effects.get_child_count()).is_equal(nodes)
	for kind: int in [Effects.CHIP, Effects.PUFF]:
		assert_int(_effects._pools[kind].instance_count).is_equal(Effects.MOST[kind])
		assert_int(_effects._next[kind]).is_between(0, Effects.MOST[kind] - 1)
	_effects._process(0.01)  # die letzten zerspringen noch
	_effects._process(2.0)
	assert_bool(_effects._shown.any(func(pool: Node3D) -> bool: return pool.visible)).is_false()  # leer wird er gar nicht gezeichnet


## Aus der Karte und in der Ferne wäre ein Splitter kleiner als ein Bildpunkt.
func test_splinters_only_fly_near_the_eye() -> void:
	var box := AABB(Vector3.ZERO, Vector3.ONE)
	var camera: Camera3D = _camera(Vector3(0, 0, Effects.CHIP_VIEW + 2.0))
	Effects.chips(box, Vector3(0.5, 1.6, 3.0), STONE, 4)
	Effects.burst(Vector3i.ZERO, STONE)
	_effects._process(0.01)
	assert_int(_effects._next[Effects.CHIP]).is_equal(0)
	camera.position.z = Effects.CHIP_VIEW
	Effects.chips(box, Vector3(0.5, 1.6, 3.0), STONE, 4)
	assert_int(_effects._next[Effects.CHIP]).is_equal(4)


## Ein neuer Bauplatz räumt auch die Luft über dem Boden weg. Die zerspringt nicht.
func test_air_does_not_break() -> void:
	_camera(Vector3(0, 2, 8))
	Effects.burst(Vector3i.ZERO, {})
	_effects._process(0.01)
	assert_array(_effects._next).is_equal([0, 0] as Array[int])


## Eine Fackel ist nur ein Stiel: ein paar Späne, kein Staub.
func test_a_torch_breaks_into_a_few_splinters() -> void:
	_camera(Vector3(0, 2, 8))
	Effects.burst(Vector3i.ZERO, GameData.load_json(GameData.BLOCKS_PATH)["torch"])
	_effects._process(0.01)
	assert_array(_effects._next).is_equal([4, 0] as Array[int])


func test_splinters_fall_to_the_ground_below() -> void:
	_world.solid = {Vector3i(0, -1, 0): "grass", Vector3i(4, -4, 0): "stone"}
	assert_float(_effects._ground_under(Vector3(0.5, 0.5, 0.5))).is_equal(0.0)
	assert_float(_effects._ground_under(Vector3(4.5, 0.5, 0.5))).is_equal(-3.0)
	assert_float(_effects._ground_under(Vector3(9.5, 0.5, 0.5))).is_equal(-6.0)  # tiefer sucht sie nicht


## Zwei Raketen kurz nacheinander: Rauch gibt es zweimal, den grellen Ball und das Licht nur einmal. Schneller als dreimal in der Sekunde darf
## nichts blitzen.
func test_explosions_do_not_flicker() -> void:
	Effects.blast(Vector3.ZERO, 3.0, Color.ORANGE)
	assert_int(_effects._next[Effects.PUFF]).is_equal(17)
	_effects._process(0.1)
	assert_bool(_effects._light.visible).is_true()
	assert_bool(_effects._light.shadow_enabled).is_false()
	var energy: float = _effects._light.light_energy
	Effects.blast(Vector3(9, 0, 0), 3.0, Color.ORANGE)
	assert_int(_effects._next[Effects.PUFF]).is_equal(17 + 16)
	assert_float(_effects._light.global_position.x).is_equal(0.0)
	_effects._process(0.05)
	assert_float(_effects._light.light_energy).is_less(energy)
	_effects._process(Effects.SHINING - 0.1)
	Effects.blast(Vector3(9, 0, 0), 3.0, Color.ORANGE)
	assert_int(_effects._next[Effects.PUFF]).is_equal(17 + 16 + 17)
	assert_float(_effects._light.global_position.x).is_equal(9.0)
	_effects._process(Effects.SHINING)
	assert_bool(_effects._light.visible).is_false()


## Merkt sich, wie stark jedes geworfene Teilchen glüht (0 = gar nicht, 2 = der grelle Ball) und wie schmal es ist.
class Watched extends Effects:
	var glow: Array[float] = []
	var slims: Array[float] = []
	var colors: Array[Color] = []

	func _throw(kind: int, at: Vector3, speed: Vector3, size: float, life: float, last: float, color: Color, delay: float = 0.0, more: float = 0.0,
			slim: float = 0.0) -> void:
		glow.append(color.a)
		slims.append(slim)
		colors.append(color)
		super(kind, at, speed, size, life, last, color, delay, more, slim)


## Holz fliegt in Spänen davon, alles andere in Brocken.
func test_wood_gives_slim_chips() -> void:
	_camera(Vector3(0, 2, 8))
	var effects: Watched = auto_free(Watched.new())
	add_child(effects)
	effects.set_process(false)
	effects.setup(_world)
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	for case: Array in [["log", 1.0], ["planks", 1.0], ["stone", 0.0], ["dirt", 0.0]]:
		effects.slims.clear()
		Effects.chips(AABB(Vector3.ZERO, Vector3.ONE), Vector3(0.5, 1.6, 3.0), blocks[case[0]], 2)
		assert_array(effects.slims).override_failure_message(case[0]).is_equal([case[1], case[1]] as Array[float])


## Nahe Explosionen dicht nacheinander: Nur die erste leuchtet, die nächste raucht bloß. Weit weg füllt keine genug vom Bild, dort leuchtet jede.
## Das eine Licht bleibt bei der nahen und geht erst danach mit.
func test_only_one_near_explosion_glows_at_a_time() -> void:
	_camera(Vector3(0, 2, 8))
	var effects: Watched = auto_free(Watched.new())
	add_child(effects)
	effects.set_process(false)
	effects.setup(_world)
	var brightest: Array = []
	for at: Vector3 in [Vector3.ZERO, Vector3(2, 0, 0), Vector3(0, 0, -60), Vector3(2, 0, -60)]:
		effects.glow.clear()
		Effects.blast(at, 3.0, Color.ORANGE)
		brightest.append(effects.glow.max())
	assert_array(brightest).is_equal([2.0, 0.0, 2.0, 2.0])
	assert_float(effects._light.global_position.z).is_equal(0.0)
	effects._process(Effects.SHINING)
	Effects.blast(Vector3(0, 0, -60), 3.0, Color.ORANGE)
	effects._process(0.1)
	assert_float(effects._light.global_position.z).is_equal(-60.0)
	assert_bool(effects._light.visible).is_true()


## Funken fliegen immer, Brocken nur, wo ein Krater entsteht. Zu sehen ist beides sofort, nicht erst im nächsten Bild.
func test_a_crater_throws_out_its_blocks() -> void:
	_camera(Vector3(0, 2, 8))
	_effects._process(2.0)
	Effects.burst(Vector3i(9, -1, 0), STONE)  # den hat im selben Bild ein Sammler abgebaut
	Effects.blast(Vector3.ZERO, 3.0, Color.ORANGE)
	assert_int(_effects._next[Effects.CHIP]).is_equal(16)
	assert_bool(_effects._shown.all(func(pool: Node3D) -> bool: return pool.visible)).is_true()
	Effects.burst(Vector3i(1, -1, 0), STONE)
	Effects.blast(Vector3.ZERO, 3.0, Color.ORANGE)
	assert_int(_effects._next[Effects.CHIP]).is_equal(16 + 16 + 24)


## Aus einem See spritzt Wasser, keine Erde: Auch was der Krater unter dem heilen Grund wegriss, bleibt unten.
func test_a_blast_in_a_lake_throws_water() -> void:
	_camera(Vector3(0, 2, 8))
	var effects: Watched = auto_free(Watched.new())
	add_child(effects)
	effects.set_process(false)
	effects.setup(_world)
	_world.solid = {Vector3i(0, 0, 0): "water"}
	Effects.burst(Vector3i(0, -2, 0), {"color": "#ff0000"})
	Effects.blast(Vector3(0.5, 0.0, 0.5), 3.0, Color.ORANGE)
	assert_int(effects._next[Effects.CHIP]).is_equal(16 + 24)
	for color: Color in effects.colors.slice(-24):
		assert_float(color.b).override_failure_message(str(color)).is_greater(color.r)


func _shot(from: Vector3, to: Vector3, more: Dictionary = {}) -> Arrow:
	return Arrow.create(self, from, to, 1.0, {"model": "arrow", "lands": "arrow_hit"}.merged(more, true), null, _world)


## Danebengeschossenes steckt mit der Spitze im Block, bis er weg ist oder ein paar Sekunden vorbei sind.
func test_a_missed_arrow_sticks_in_its_block() -> void:
	for gone: bool in [false, true]:
		_world.solid = {Vector3i(0, 0, -1): "log"}
		var arrow: Arrow = _shot(Vector3(0.5, 0.5, 3.0), Vector3(0.5, 0.5, 0.0), {"model": "spear", "length": 1.3} if gone else {})
		arrow.global_position = arrow._aim
		var look: Node3D = arrow.get_child(0)
		arrow._land(null)
		assert_bool(arrow.is_queued_for_deletion()).is_true()
		assert_object(look.get_parent()).is_same(_effects)
		var box: AABB = look.global_transform * Models.bounds_of(look)
		assert_float(box.position.z).is_equal_approx(-Effects.DEEP, 0.001)
		assert_float(box.end.z).is_equal_approx((1.3 if gone else Arrow.MODEL_LENGTH) - Effects.DEEP, 0.001)
		_effects._process(5.0)
		assert_bool(look.is_queued_for_deletion()).is_false()
		if gone:
			_world.solid.clear()
		_effects._process(0.1 if gone else 1.1)
		assert_bool(look.is_queued_for_deletion()).is_true()


## Einheiten zielen auf die Körpermitte: Weicht einer aus, steckt der Pfeil dahinter schräg im Boden. Ist da keiner, verschwindet er.
func test_an_arrow_past_its_target_sticks_in_the_ground() -> void:
	_world.solid = {Vector3i(0, -1, -1): "grass"}
	var arrow: Arrow = _shot(Vector3(0.5, 1.0, 9.0), Vector3(0.5, 0.9, 0.2))
	arrow.global_position = arrow._aim
	var look: Node3D = arrow.get_child(0)
	arrow._land(null)
	assert_object(look.get_parent()).is_same(_effects)
	var tip: Vector3 = look.global_transform * Vector3(0.0, Models.bounds_of(look).end.y, 0.0)
	assert_vector(tip).is_equal_approx(Vector3(0.5, 0.0, -0.3) - arrow.global_basis.z * Effects.DEEP, Vector3.ONE * 0.01)
	assert_float(-arrow.global_basis.z.y).is_equal_approx(-sin(Effects.SLANT), 0.001)
	_world.solid.clear()
	arrow = _shot(Vector3(0.5, 1.0, 9.0), Vector3(0.5, 0.9, 0.2))
	arrow.global_position = arrow._aim
	look = arrow.get_child(0)
	arrow._land(null)
	assert_object(look.get_parent()).is_same(arrow)


func test_only_so_many_arrows_stick() -> void:
	_world.solid = {Vector3i(0, 0, -1): "log"}
	for i: int in 40:
		var arrow: Arrow = _shot(Vector3(0.5, 0.5, 3.0), Vector3(0.5, 0.5, 0.0))
		arrow.global_position = arrow._aim
		arrow._land(null)
	assert_int(_effects._stuck.size()).is_equal(Effects.MOST_STUCK)


## Rakete und Feuerkugel rauchen alle anderthalb Blöcke, ein Pfeil nie.
func test_only_what_explodes_leaves_a_trail() -> void:
	for shot: Array in [[{}, 0], [{"explosion": {"radius": 2.0}}, 5]]:
		_effects._next[Effects.PUFF] = 0
		var arrow: Arrow = _shot(Vector3.ZERO, Vector3(0, 0, -30), shot[0])
		while Vector3.ZERO.distance_to(arrow.global_position) < 9.0:
			arrow._process(0.02)
		assert_int(_effects._next[Effects.PUFF]).is_equal(shot[1])
		arrow.free()


## Wolken sind Achtecke, weil ein Viereck um sie zu drei Fünfteln leer wäre. Von der gemalten Wolke darf dabei nichts verloren gehen.
func test_the_octagon_leaves_every_cloud_whole() -> void:
	var picture: Image = (load("res://assets/effects/smoke.png") as Texture2D).get_image()
	if picture.is_compressed():
		picture.decompress()
	var half: int = picture.get_width() / 2  # vier Wolken in einem Bild
	var farthest: float = 0.0
	for x: int in half * 2:
		for y: int in half * 2:
			if picture.get_pixel(x, y).a > 0.0:
				farthest = maxf(farthest, (Vector2(x % half, y % half) + Vector2.ONE * (0.5 - half / 2.0)).length() / half)
	assert_float(farthest).is_greater(0.1)
	var arrays: Array = Effects._octagon().surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in 8:
		assert_float(((corners[i] + corners[(i + 1) % 8]) / 2.0).length()).is_greater(farthest)
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_int(order.size()).is_equal(18)
	for i: int in range(0, order.size(), 3):  # Vorderseite zur Kamera, sonst kommt das Licht von unten
		var from: Vector3 = corners[order[i]]
		assert_float((corners[order[i + 1]] - from).cross(corners[order[i + 2]] - from).z).is_less(0.0)


## Zwei Ringe zugleich: jeder in seiner Farbe, gezeichnet gleich. Nach dem letzten vergisst Godot nicht, wie das geht (sonst stockt der nächste).
func test_every_ring_has_its_own_color() -> void:
	for color: Color in [Color.RED, Color.BLUE]:
		AbilityRing.spread(_effects, Vector3.ZERO, 3.0, color)
	var looks: Array = _effects.get_children().filter(func(child: Node) -> bool: return child is AbilityRing).map(
		func(ring: AbilityRing) -> StandardMaterial3D: return ring.mesh.surface_get_material(0))
	assert_array(looks.map(func(look: StandardMaterial3D) -> Color: return look.albedo_color)).is_equal([Color.RED, Color.BLUE])
	for look: StandardMaterial3D in looks:
		assert_object(look.albedo_texture).is_same(AbilityRing._look.albedo_texture)
