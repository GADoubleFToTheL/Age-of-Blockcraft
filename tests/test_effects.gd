extends GdUnitTestSuite
## Alles Kurzlebige (Effects): Getroffene blitzen und zucken, Besiegte fallen um, Splitter fliegen, der Bildrand der Figur.

const CellWorld = preload("res://tests/test_firearms.gd").CellWorld
const SOLDIER: Dictionary = {"health": 10.0, "damage": 1.0, "model": "swordsman", "weapon": "iron_sword"}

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
	_world.solid[Vector3i(0, -1, 0)] = "grass"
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


## Ein Krater nimmt bis zu 65 Blöcke auf einmal weg. Es entsteht trotzdem kein Knoten und kein Teilchen mehr, als es geben darf.
func test_splinters_and_dust_come_from_one_fixed_store() -> void:
	_camera(Vector3(0, 2, 8))
	var nodes: int = _effects.get_child_count()
	for i: int in 500:
		Effects.burst(Vector3i.ZERO, {"color": "#938e88"})
	_effects._process(0.01)
	assert_int(_effects._next[Effects.CHIP]).is_equal(Effects.MOST_BURSTS * 12)
	assert_int(_effects._next[Effects.PUFF]).is_equal(Effects.MOST_BURSTS * 2)
	for frame: int in 200:
		_effects._process(0.01)
		for i: int in 10:
			Effects.burst(Vector3i.ZERO, {})
	assert_int(_effects.get_child_count()).is_equal(nodes)
	for kind: int in [Effects.CHIP, Effects.PUFF]:
		assert_int(_effects._pools[kind].instance_count).is_equal(Effects.MOST[kind])
		assert_int(_effects._next[kind]).is_between(0, Effects.MOST[kind] - 1)


## Aus der Karte und in der Ferne wäre ein Splitter kleiner als ein Bildpunkt.
func test_splinters_only_fly_near_the_eye() -> void:
	var box := AABB(Vector3.ZERO, Vector3.ONE)
	var camera: Camera3D = _camera(Vector3(0, 0, Effects.CHIP_VIEW + 2.0))
	Effects.chips(box, Vector3(0.5, 1.6, 3.0), {}, 4)
	Effects.burst(Vector3i.ZERO, {})
	_effects._process(0.01)
	assert_int(_effects._next[Effects.CHIP]).is_equal(0)
	camera.position.z = Effects.CHIP_VIEW
	Effects.chips(box, Vector3(0.5, 1.6, 3.0), {}, 4)
	assert_int(_effects._next[Effects.CHIP]).is_equal(4)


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
