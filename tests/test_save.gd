extends GdUnitTestSuite
## Speichern und Laden: die Datei selbst und der Stand jedes Teils (Inventar, Forschung, Gebäude, Einheit, Gegner, Wald, Gelände).

const ITEMS: Dictionary = {"wood": {"stack_size": 64}, "axe": {"stack_size": 1, "equipment": {"slot": "tool"}},
	"coat": {"stack_size": 1, "equipment": {"slot": "armor"}}}
const BARRACKS: Dictionary = {"size": [4, 2, 3], "build_time": 20.0, "health": 400.0, "opens": "training"}
const UNITS: Dictionary = {"clubman": {"trained_in": "barracks", "train_time": 10.0, "health": 40.0, "damage": 4.0}}
const BLOCKS: Array = ["stone", "dirt", "grass"]
const MODES: Dictionary = {"normal": {"name": "Normal"}}
const REAL_SAVE: String = "res://tests/saves/mit_klasse_44min.sav"


func before() -> void:
	SaveGame.dir = "user://test_saves"
	SaveGame.settle_seconds = 0.0  # jeder Stand gilt sofort als sicher auf der Platte


func after() -> void:
	_empty_folder()
	DirAccess.remove_absolute(SaveGame.dir)
	SaveGame.dir = "user://saves"
	SaveGame.settle_seconds = 60.0


func _empty_folder() -> void:
	for file: String in DirAccess.get_files_at(SaveGame.dir):
		DirAccess.remove_absolute(SaveGame.dir.path_join(file))


func _store(file_path: String, content: PackedByteArray) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_buffer(content)
	file.close()
	SaveGame._sound.clear()  # im Spiel liegen zwischen Prüfung und Schaden Sekunden, hier sähe die Datei noch gleich alt aus


func test_file_keeps_whole_numbers_and_block_positions() -> void:
	var state: Dictionary = {"stock": {"wood": 12}, "terrain": {Vector3i(-1, 0, 2): PackedByteArray([1, 2, 3])}, "at": Vector3(1.5, 2, 3)}
	assert_bool(SaveGame.write(1, {"mode": "normal", "play_time": 90.0}, state)).is_true()
	var header: Dictionary = SaveGame.read_header(1)
	assert_str(header["mode"]).is_equal("normal")
	assert_int(header["version"]).is_equal(SaveGame.VERSION)
	var loaded: Dictionary = SaveGame.read(1)
	assert_dict(loaded).is_equal(state)
	assert_int(typeof(loaded["stock"]["wood"])).is_equal(TYPE_INT)  # JSON würde 12.0 daraus machen
	assert_bool(loaded["terrain"].has(Vector3i(-1, 0, 2))).is_true()
	assert_bool(FileAccess.file_exists(SaveGame.path(1) + ".tmp")).is_false()
	# Ein zweites Speichern ersetzt den Stand.
	assert_bool(SaveGame.write(1, {"mode": "normal"}, {"stock": {"wood": 13}})).is_true()
	assert_int(SaveGame.read(1)["stock"]["wood"]).is_equal(13)


func test_empty_or_broken_slot_reads_as_nothing() -> void:
	assert_dict(SaveGame.read_header(2)).is_empty()
	assert_dict(SaveGame.read(2)).is_empty()
	SaveGame.write(3, {"mode": "normal"}, {"a": 1})
	var file := FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_var({"mode": "normal"})  # nur Kopfdaten, der Stand fehlt (abgeschnittene Datei)
	file.close()
	assert_dict(SaveGame.read_header(3)).is_empty()  # einer halben Datei wird gar nichts geglaubt
	assert_dict(SaveGame.read(3)).is_empty()


func test_broken_file_is_not_offered_but_still_counts_as_occupied() -> void:
	assert_str(SaveGame.slot_problem(2, BLOCKS, MODES)).is_equal(SaveGame.NO_SAVE)
	assert_bool(SaveGame.exists(2)).is_false()
	var header: Dictionary = {"mode": "normal", "block_names": BLOCKS}
	SaveGame.write(3, header, {"a": 1})
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_empty()
	var file := FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_var(header)  # Kopfdaten heil, der Stand fehlt
	file.close()
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_equal(SaveGame.BROKEN)
	file = FileAccess.open(SaveGame.path(3), FileAccess.WRITE)
	file.store_string("x")  # gar nicht lesbar: trotzdem belegt, damit vor dem Überschreiben gewarnt wird
	file.close()
	assert_str(SaveGame.slot_problem(3, BLOCKS, MODES)).is_equal(SaveGame.BROKEN)
	assert_bool(SaveGame.exists(3)).is_true()
	assert_str(MainMenu.save_text({}, MODES, {}, {}, SaveGame.BROKEN)).contains("nicht ladbar")


## Alle Arten, auf die eine Datei kaputtgehen kann: abgeschnitten, leer, genullt, Zufall, einzelne Bytes und Bits, vertauscht,
## riesige Längen, falsche Typen, angehängt, Lücke, halb alt und halb neu. header_end: hier fängt der Stand an.
func _damages(content: PackedByteArray, other: PackedByteArray) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = 18
	var size: int = content.size()
	var header_end: int = 4 + content.decode_u32(0)
	var state_end: int = header_end + 4 + content.decode_u32(header_end)
	var result: Dictionary = {"leer": PackedByteArray(), "Text": "Hallo".to_utf8_buffer(),
		"angehängt: ein Byte": content + PackedByteArray([0]), "angehängt: viel": content + content.slice(0, 1000),
		"halb neu, halb alt": content.slice(0, size / 2) + other.slice(size / 2),
		"falscher Typ": SaveGame._record("mode") + SaveGame._record([1, 2])}
	for at: int in [1, 3, 4, 5, header_end - 1, header_end, header_end + 1, header_end + 4, size / 4, size / 2, state_end - 1, state_end, size - 1]:
		if at < size:
			result["abgeschnitten bei %d" % at] = content.slice(0, at)
	for i: int in 10:
		result["abgeschnitten, Zufall %d" % i] = content.slice(0, random.randi_range(1, size - 1))
	for span: Vector2i in [Vector2i(0, size), Vector2i(size / 2, size), Vector2i(0, 512), Vector2i(4096, 8192), Vector2i(size - 512, size)]:
		var zeros := PackedByteArray()
		zeros.resize(mini(span.y, size) - span.x)
		result["genullt %s" % span] = content.slice(0, span.x) + zeros + content.slice(mini(span.y, size))
	for at: int in [0, header_end, state_end]:  # die drei Längen in der Datei
		for length: int in [0xFFFFFFFF, 0x7FFFFFFF, 0]:
			var long: PackedByteArray = content.duplicate()
			if at + 4 <= size:
				long.encode_u32(at, length)
				result["Länge %d bei %d" % [length, at]] = long
	for i: int in 10:
		var at: int = random.randi_range(0, size - 200)
		var noise: PackedByteArray = content.duplicate()
		for offset: int in 100:
			noise[at + offset] = random.randi_range(0, 255)
		result["Zufallsbytes bei %d" % at] = noise
		result["Lücke bei %d" % at] = content.slice(0, at) + content.slice(at + random.randi_range(1, 199))
	for i: int in 30:
		var at: int = random.randi_range(0, size - 1)
		var flipped: PackedByteArray = content.duplicate()
		flipped[at] = flipped[at] ^ (random.randi_range(1, 255) if i < 15 else 1 << random.randi_range(0, 7))
		result["ein Byte oder Bit bei %d" % at] = flipped
		var swapped: PackedByteArray = content.duplicate()
		var to: int = random.randi_range(0, size - 1)
		swapped[at] = content[to]
		swapped[to] = content[at]
		if swapped != content:
			result["vertauscht %d und %d" % [at, to]] = swapped
	return result


## Ein echter Stand von 44 Minuten als letzter, ein anderer als voriger: jeder Schaden am letzten fällt auf, und der vorige lädt
## jedes Mal. Die beschädigte Datei bleibt liegen, wie sie ist.
func test_every_damage_is_noticed_and_the_previous_save_loads() -> void:
	_empty_folder()
	var block_names: Array = WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH))
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var save: Array = SaveGame._load(REAL_SAVE)
	var before_state: Dictionary = (save[1] as Dictionary).merged({"play_time": 2000.0}, true)
	assert_bool(SaveGame.write(1, save[0].merged({"play_time": 2000.0}, true), before_state)).is_true()
	assert_bool(SaveGame.write(1, save[0], save[1])).is_true()
	assert_dict(SaveGame.read(1)).is_equal(save[1])
	var last: PackedByteArray = FileAccess.get_file_as_bytes(SaveGame.path(1))
	var previous: PackedByteArray = FileAccess.get_file_as_bytes(SaveGame.previous_path(1))
	var damages: Dictionary = _damages(last, previous)
	assert_int(damages.size()).is_greater(100)
	for what: String in damages:
		_empty_folder()
		_store(SaveGame.path(1), damages[what])
		_store(SaveGame.previous_path(1), previous)
		var found: Array = [SaveGame.slot_problem(1, block_names, modes), SaveGame.read_header(1), SaveGame.read(1),
			SaveGame.slot_problem(1, block_names, modes, SaveGame.PREVIOUS), SaveGame.read_header(1, SaveGame.PREVIOUS)["play_time"]]
		assert_array(found).override_failure_message(what).is_equal([SaveGame.BROKEN, {}, {}, "", 2000.0])
		assert_bool(SaveGame.take(1, SaveGame.PREVIOUS)).override_failure_message(what).is_true()
		assert_bool(SaveGame.read(1) == before_state).override_failure_message(what).is_true()
		assert_bool(FileAccess.get_file_as_bytes(SaveGame.damaged_path(1, 1)) == damages[what]).override_failure_message(what).is_true()


## Stände von früher haben keine Prüfzahl. Ein geänderter Wert fällt dort nicht immer auf, aber kein Schaden bringt den
## Startbildschirm durcheinander, und alles, was die Datei auseinanderreißt, wird erkannt.
func test_damaged_saves_from_before_the_checksum_are_handled() -> void:
	var block_names: Array = WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH))
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	for file: String in ["mit_schwierigkeitsgrad.sav", "mit_klasse_44min.sav"]:
		var content: PackedByteArray = FileAccess.get_file_as_bytes("res://tests/saves/" + file)
		var damages: Dictionary = _damages(content, FileAccess.get_file_as_bytes("res://tests/saves/ohne_klasse.sav"))
		for what: String in damages:
			_empty_folder()
			_store(SaveGame.path(1), damages[what])
			var problem: String = SaveGame.slot_problem(1, block_names, modes)
			assert_str(MainMenu.save_text(SaveGame.read_header(1), modes, {}, {}, problem)).override_failure_message(what).is_not_empty()
			if not (what.begins_with("ein Byte") or what.begins_with("vertauscht") or what.begins_with("Zufallsbytes")):
				assert_str(problem).override_failure_message("%s, %s" % [file, what]).is_equal(SaveGame.BROKEN)
	# Falsche Typen in einer sonst heilen Datei: Der Startbildschirm und die Welt rechnen damit weiter und brächen ab.
	var save: Array = SaveGame._load(REAL_SAVE)
	for part: int in 2:
		for key: String in SaveGame.TYPES:
			if save[part].has(key):
				var wrong: Array = save.duplicate(true)
				wrong[part][key] = "7" if SaveGame.TYPES[key] == TYPE_INT else 7
				_store(SaveGame.path(1), SaveGame._record(wrong[0]) + SaveGame._record(wrong[1]))
				assert_str(SaveGame.slot_problem(1, block_names, modes)).override_failure_message(key).is_equal(SaveGame.BROKEN)


## Wo auch immer der Rechner beim Speichern ausgeht: danach ist der neue oder der bisherige Stand da und der vorige auch.
func test_power_failure_at_every_step_of_saving() -> void:
	var files: Array[PackedByteArray] = []
	for wood: int in [1, 2, 3]:
		_empty_folder()
		SaveGame.write(1, {"mode": "normal", "game": 1, "block_names": BLOCKS}, {"wood": wood})
		files.append(FileAccess.get_file_as_bytes(SaveGame.path(1)))
	var half: PackedByteArray = files[2].slice(0, 60)
	var zeros: PackedByteArray = files[2].duplicate()
	zeros.fill(0)
	var gone := PackedByteArray()  # diese Datei gibt es nicht
	# [Zwischendatei, letzter, ersetzter, voriger] -> [Holz im letzten Stand (0 = beschädigt), Holz im vorigen]
	for step: Array in [
			[half, files[1], gone, files[0], 2, 1],  # mitten im Schreiben der Zwischendatei
			[files[2], files[1], gone, files[0], 2, 1],  # Zwischendatei fertig, noch nichts umbenannt
			[files[2], gone, files[1], files[0], 3, 2],  # der bisherige hat Platz gemacht
			[gone, files[2], files[1], files[0], 3, 2],  # der neue liegt, der bisherige ist noch nicht der vorige
			[gone, files[2], files[1], gone, 3, 2],  # Windows: der alte vorige ist gelöscht, der bisherige noch nicht verschoben
			[gone, files[2], gone, files[1], 3, 2],  # fertig
			[zeros, gone, files[1], files[0], 0, 2],  # der neue hat seinen Namen, aber sein Inhalt kam nie auf der Platte an
			[gone, zeros, files[1], files[0], 0, 2],
			[gone, zeros, gone, files[1], 0, 2],
			[gone, zeros, zeros, files[0], 0, 1],  # zwei junge Stände, beide nicht auf der Platte: der alte vorige bleibt
			[gone, gone, files[1], files[0], 2, 1],  # beim Tauschen mit dem vorigen Spiel (take): zurück auf Anfang
			[files[2], gone, gone, files[1], 3, 2],  # so blieb es bei der Fassung davor liegen
			[files[2], zeros, gone, files[0], 3, 1]]:  # letzter kaputt, Zwischendatei heil: dann gilt sie
		_empty_folder()
		for i: int in 4:
			if not (step[i] as PackedByteArray).is_empty():
				_store([SaveGame.path(1) + ".tmp", SaveGame.path(1), SaveGame.replaced_path(1), SaveGame.previous_path(1)][i], step[i])
		assert_bool(SaveGame.exists(1)).is_true()
		assert_array([SaveGame.read(1).get("wood", 0), SaveGame.read(1, SaveGame.PREVIOUS).get("wood", 0)]).override_failure_message(str(step)).is_equal([step[4], step[5]])
		assert_str(SaveGame.slot_problem(1, BLOCKS, MODES)).is_equal("" if step[4] > 0 else SaveGame.BROKEN)
		SaveGame._sound.clear()
		# Weiterspielen und speichern geht danach ganz normal, und der heile Stand davor bleibt.
		assert_bool(SaveGame.write(1, {"mode": "normal", "game": 1, "block_names": BLOCKS}, {"wood": 9})).is_true()
		assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([9, step[4] if step[4] > 0 else step[5]])


func test_a_damaged_save_never_replaces_the_previous_one() -> void:
	_empty_folder()
	for wood: int in [1, 2]:
		SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": wood})
	for number: int in [1, 2]:
		_store(SaveGame.path(1), PackedByteArray([number, 0, 0, 0]))
		assert_bool(SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 10 + number})).is_true()  # etwa das automatische Speichern
		assert_int(SaveGame.read(1)["wood"]).is_equal(10 + number)
		assert_int(SaveGame.read(1, SaveGame.PREVIOUS)["wood"]).is_equal(1)  # nie durch den beschädigten ersetzt
		assert_array(FileAccess.get_file_as_bytes(SaveGame.damaged_path(1, number))).is_equal(PackedByteArray([number, 0, 0, 0]))
	_store(SaveGame.previous_path(1), PackedByteArray([3, 0, 0, 0]))  # auch ein beschädigter voriger wird nicht überschrieben
	assert_bool(SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 13})).is_true()
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([13, 12])
	assert_array(FileAccess.get_file_as_bytes(SaveGame.damaged_path(1, 3))).is_equal(PackedByteArray([3, 0, 0, 0]))


## Zweimal kurz nacheinander gespeichert: beide neuen Stände sind vielleicht noch nicht auf der Platte, also bleibt der ältere.
func test_two_quick_saves_keep_the_older_previous_save() -> void:
	_empty_folder()
	for wood: int in [1, 2]:
		SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": wood})
	SaveGame.settle_seconds = 60.0
	SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 3})
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([3, 1])
	_store(SaveGame.previous_path(1), PackedByteArray([7]))  # es gibt keinen heilen vorigen: dann lieber den jungen
	SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 4})
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([4, 3])
	SaveGame.write(2, {"mode": "normal", "game": 1}, {"wood": 5})
	DirAccess.copy_absolute(SaveGame.path(2), SaveGame.path(1))  # ein fremder Stand bleibt immer liegen, auch ein ganz junger
	SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 6})
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([6, 5])
	SaveGame.remember(1)  # „Neues Spiel“ gleich nach dem Speichern: der letzte Stand des alten Spiels muss bleiben, nicht der davor
	for wood: int in [0, 1, 2]:
		SaveGame.write(1, {"mode": "normal", "game": 7}, {"wood": wood})
	SaveGame.settle_seconds = 0.0
	assert_array(_woods()).is_equal([2, 5, 6])  # die 5 ist noch vom alten Spiel: Von den eigenen ist keiner sicher auf der Platte


## Gespeichert, gleich das vorige Spiel geladen und wieder gespeichert: Der letzte Stand des anderen ist vielleicht noch nicht auf der
## Platte. Also bleibt auch der davor liegen.
func test_a_young_save_never_replaces_an_older_one() -> void:
	_empty_folder()
	for step: Array in [[2, 20], [1, 10], [1, 11]]:
		SaveGame.write(1, {"mode": "normal", "game": step[0]}, {"wood": step[1]})
	SaveGame.settle_seconds = 60.0
	SaveGame.take(1, SaveGame.OTHER_GAME)
	SaveGame.remember(1)  # den geladenen Stand hat ein früherer Lauf geschrieben, nicht dieser
	SaveGame.write(1, {"mode": "normal", "game": 2}, {"wood": 21})
	SaveGame.settle_seconds = 0.0
	assert_array(_woods()).is_equal([21, 20, 11])
	assert_array(_all_woods()).is_equal([10, 11, 20, 21])


## Holz im letzten und im vorigen Stand von Platz 1 und im vorigen Spiel (0 = fehlt oder kaputt).
func _woods() -> Array:
	return [SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME].map(func(which: int) -> int: return SaveGame.read(1, which).get("wood", 0))


## Holz in jeder heilen Datei des Ordners, auch in den beiseitegelegten.
func _all_woods() -> Array:
	var result: Array = Array(DirAccess.get_files_at(SaveGame.dir)).map(func(file: String) -> int:
		var parts: Array = SaveGame._load(SaveGame.dir.path_join(file))
		return 0 if parts.is_empty() else parts[1]["wood"])
	result.sort()
	return result


## Zwei Spiele auf einem Platz: Weiterspielen verdrängt das andere nie, egal welches der beiden. Das tut erst ein drittes.
func test_playing_on_never_replaces_the_other_game() -> void:
	var save := func(game: int, wood: int) -> void: assert_bool(SaveGame.write(1, {"mode": "normal", "game": game}, {"wood": wood})).is_true()
	_empty_folder()
	for step: Array in [[1, 10, [10, 0, 0]], [1, 11, [11, 10, 0]],
			[2, 20, [20, 10, 11]], [2, 21, [21, 20, 11]], [2, 22, [22, 21, 11]]]:  # „Neues Spiel“ und weiterspielen
		save.call(step[0], step[1])
		assert_array(_woods()).is_equal(step[2])
	assert_bool(SaveGame.take(1, SaveGame.OTHER_GAME)).is_true()
	assert_array(_woods()).is_equal([11, 21, 22])
	SaveGame.remember(1)  # wie nach einem Neustart: Wer lädt und speichert, wird nicht nach dem Spiel daneben gefragt
	SaveGame.read(1)
	assert_str(SaveGame.other_save(1)).is_empty()
	save.call(1, 12)
	save.call(1, 13)
	assert_array(_woods()).is_equal([13, 12, 22])
	assert_array(_all_woods()).is_equal([12, 13, 22])  # bis hierher liegt nichts Überflüssiges herum
	save.call(3, 30)  # noch ein „Neues Spiel“: Das vorige steht nicht mehr da, davor warnt der Startbildschirm. Seine Datei bleibt.
	save.call(3, 31)
	assert_array(_woods()).is_equal([31, 30, 13])
	assert_array(_all_woods()).is_equal([13, 22, 30, 31])


## Stände von früher haben keine Kennung. Zwei davon sind trotzdem zwei Spiele, und wer einen weiterspielt, behält das andere.
func test_two_saves_without_an_id_are_two_games() -> void:
	_empty_folder()
	SaveGame.write(1, {"mode": "normal"}, {"wood": 1})
	DirAccess.rename_absolute(SaveGame.path(1), SaveGame.other_game_path(1))
	SaveGame.write(1, {"mode": "normal"}, {"wood": 2})
	assert_bool(SaveGame.take(1, SaveGame.OTHER_GAME)).is_true()
	assert_array(_woods()).is_equal([1, 0, 2])
	var game: int = SaveGame.read_header(1)["game"]  # damit spielt die Welt weiter
	for wood: int in [3, 4]:
		SaveGame.write(1, {"mode": "normal", "game": game}, {"wood": wood})
	assert_array(_woods()).is_equal([4, 3, 2])
	_empty_folder()
	for step: Array in [[SaveGame.path(1), 1], [SaveGame.replaced_path(1), 2]]:  # mitten im Tauschen ging der Rechner aus
		SaveGame.write(2, {"mode": "normal"}, {"wood": step[1]})
		DirAccess.rename_absolute(SaveGame.path(2), step[0])
	assert_array(_woods()).is_equal([1, 0, 2])


## Das vorige Spiel lässt sich nicht ablegen (ein anderes Programm hält die Datei fest): Es wartet, und das nächste Speichern
## überschreibt es nicht.
func test_blocked_other_game_is_never_overwritten() -> void:
	_empty_folder()
	SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 1})
	DirAccess.make_dir_absolute(SaveGame.other_game_path(1))  # über einen Ordner lässt sich keine Datei schieben
	for wood: int in [2, 3]:
		assert_bool(SaveGame.write(1, {"mode": "normal", "game": 2}, {"wood": wood})).is_true()
	DirAccess.remove_absolute(SaveGame.other_game_path(1))
	assert_array(_all_woods()).is_equal([1, 2, 3])


## Der letzte Stand ist kaputt, wenn ein neues Spiel beginnt oder das vorige geladen wird: Dann bleibt vom Spiel davor der vorige Stand.
func test_other_game_survives_with_its_previous_save() -> void:
	var save := func(game: int, wood: int) -> void: SaveGame.write(1, {"mode": "normal", "game": game}, {"wood": wood})
	_empty_folder()
	save.call(1, 10)
	save.call(1, 11)
	_store(SaveGame.path(1), PackedByteArray([7]))
	save.call(2, 20)
	assert_array(_woods()).is_equal([20, 0, 10])
	save.call(2, 21)
	assert_array(_woods()).is_equal([21, 20, 10])
	_store(SaveGame.path(1), PackedByteArray([7]))
	assert_bool(SaveGame.take(1, SaveGame.OTHER_GAME)).is_true()
	assert_array(_woods()).is_equal([10, 0, 20])
	assert_bool(FileAccess.file_exists(SaveGame.damaged_path(1, 2))).is_true()
	# Steht das Spiel davor schon als voriges da und ist dort weiter, bleibt es stehen, auch wenn die beiden aus zwei Fassungen sind.
	_empty_folder()
	for step: Array in [["0.2", 1, SaveGame.previous_path(1)], ["0.1", 2, SaveGame.other_game_path(1)]]:
		SaveGame.write(2, _header(1, step[1]).merged({"game_version": step[0]}, true), {"wood": step[1]})
		DirAccess.copy_absolute(SaveGame.path(2), step[2])
	_store(SaveGame.path(1), PackedByteArray([7]))
	SaveGame.write(1, _header(2, 1), {"wood": 20})
	assert_array(_woods()).is_equal([20, 1, 2])


## Geht der Rechner beim Tauschen oder beim ersten Speichern eines neuen Spiels aus, ist danach kein Spiel weg.
func test_power_failure_with_two_games_on_a_slot() -> void:
	var file_of := func(game: int, wood: int) -> PackedByteArray:
		_empty_folder()
		SaveGame.write(1, {"mode": "normal", "game": game}, {"wood": wood})
		return FileAccess.get_file_as_bytes(SaveGame.path(1))
	var a: PackedByteArray = file_of.call(1, 11)
	var a_before: PackedByteArray = file_of.call(1, 10)
	var b: PackedByteArray = file_of.call(2, 20)
	var new: PackedByteArray = file_of.call(3, 30)
	var zeros: PackedByteArray = new.duplicate()
	zeros.fill(0)
	var gone := PackedByteArray()
	SaveGame.settle_seconds = 60.0  # auch bei ganz frischen Dateien
	# [Zwischendatei, letzter, ersetzter, voriger, voriges Spiel] -> Holz im letzten, im vorigen, im vorigen Spiel
	for step: Array in [
			[gone, gone, a, a_before, b, [11, 10, 20]],  # tauschen: der letzte hat Platz gemacht
			[gone, b, a, a_before, gone, [20, 10, 11]],  # das vorige Spiel ist der letzte, der ersetzte wartet noch
			[new, a, gone, a_before, b, [11, 10, 20]],  # neues Spiel: Zwischendatei fertig, noch nichts umbenannt
			[new, gone, a, a_before, b, [30, 10, 11]],
			[gone, new, a, a_before, b, [30, 10, 11]],
			[gone, zeros, a, a_before, b, [0, 11, 20]]]:  # der erste Stand des neuen kam nie auf der Platte an
		_empty_folder()
		for i: int in 5:
			if not (step[i] as PackedByteArray).is_empty():
				_store([SaveGame.path(1) + ".tmp", SaveGame.path(1), SaveGame.replaced_path(1), SaveGame.previous_path(1), SaveGame.other_game_path(1)][i], step[i])
		assert_array(_woods()).override_failure_message(str(step[5])).is_equal(step[5])
	SaveGame.settle_seconds = 0.0


## Lässt sich der bisherige Stand nicht beiseitelegen (unter Windows hält ihn vielleicht ein anderes Programm fest), ist nicht
## gespeichert, und alles liegt noch da.
func test_failed_rename_is_reported_and_loses_nothing() -> void:
	_empty_folder()
	for wood: int in [1, 2]:
		SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": wood})
	DirAccess.make_dir_absolute(SaveGame.replaced_path(1))  # über einen Ordner lässt sich keine Datei schieben
	assert_bool(SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 3})).is_false()
	DirAccess.remove_absolute(SaveGame.replaced_path(1))
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([2, 1])
	assert_array(DirAccess.get_files_at(SaveGame.dir)).has_size(2)
	assert_bool(SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 3})).is_true()
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([3, 2])


## Ein Stand, den dieses Spiel nicht kennt, wird gemeldet; der eigene, ein leerer Platz und ein beschädigter nicht.
func test_foreign_saves_are_noticed() -> void:
	_empty_folder()
	SaveGame.remember(1)  # neues Spiel auf leerem Platz
	assert_str(SaveGame.other_save(1)).is_empty()
	SaveGame.write(1, {"mode": "normal", "game": 1}, {"wood": 1})
	assert_str(SaveGame.other_save(1)).is_empty()
	SaveGame.write(2, {"mode": "normal", "game": 1}, {"wood": 2})
	DirAccess.copy_absolute(SaveGame.path(2), SaveGame.path(1))  # als hätte ein zweites Fenster gespeichert
	var other: String = SaveGame.other_save(1)
	assert_str(other).is_not_empty()
	SaveGame.read_header(1)  # nur angesehen (Startbildschirm, Rückfrage): fremd bleibt er trotzdem
	SaveGame.slot_problem(1, BLOCKS, MODES)
	assert_str(SaveGame.other_save(1)).is_equal(other)
	SaveGame.read(1)  # geladen: jetzt ist es der eigene
	assert_str(SaveGame.other_save(1)).is_empty()
	_store(SaveGame.path(1), PackedByteArray([7]))
	assert_str(SaveGame.other_save(1)).is_empty()


## Startbildschirm: Ist der letzte Stand beschädigt, stehen die Daten des vorigen da und ein Knopf, der ihn lädt.
func test_menu_offers_the_previous_save() -> void:
	_empty_folder()
	var header: Dictionary = {"mode": "normal", "game": 1, "block_names": [], "class": "mage", "level": 3, "play_time": 60.0, "saved_at": "gestern"}
	for wood: int in [1, 2]:
		SaveGame.write(1, header, {"wood": wood})
	_store(SaveGame.path(1), PackedByteArray([7]))
	_store(SaveGame.path(2), PackedByteArray([7]))  # hier gibt es keinen vorigen
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_cards(menu)).is_equal(["Der letzte Spielstand ist beschädigt oder fehlt. Der vorige ist noch da:",
		"Platz 1 | Magier, Stufe 3 | Normal · Gegner: Mittel · 1 min | gestern", "Platz 2 | Nicht ladbar | Der Spielstand ist beschädigt", "Platz 3 | Leer"])
	var buttons: Array = menu._page.find_children("*", "Button", true, false)
	assert_array(buttons.map(func(button: Button) -> String: return button.text)).is_equal(["Löschen", "Neues Spiel", "Vorigen Stand laden",
		"Löschen", "Neues Spiel", "Neues Spiel"])
	assert_array(buttons.map(func(button: Button) -> StringName: return button.theme_type_variation)).is_equal([&"DangerButton", &"QuietButton", &"BlueButton",
		&"DangerButton", &"QuietButton", &""])  # nur auf dem leeren Platz ist „Neues Spiel“ hell
	# „Neues Spiel“ spricht von dem, was beim Klick auf dem Platz liegt, auch wenn er vorhin noch leer war (zweites Fenster).
	SaveGame.write(3, header, {"wood": 3})
	SaveGame._known.erase(3)
	(buttons[5] as Button).pressed.emit()
	assert_bool(menu.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.begins_with("Das Spiel, das hier schon liegt, bleibt erhalten"))).is_true()
	assert_str(SaveGame.other_save(3)).is_empty()  # davon war die Rede: das neue Spiel fragt beim Speichern nicht noch einmal
	menu._show_slots()
	_click(menu, "Vorigen Stand laden")
	assert_array([GameSession.slot, GameSession.load_save, GameSession.class_id, SaveGame.read(1).get("wood")]).is_equal([1, true, "mage", 1])
	_forget_choice(menu)


## „Vorigen Stand laden“ sieht noch einmal nach: Ist der letzte inzwischen heil (zweites Fenster), bleibt er, und die Liste ist neu.
func test_previous_save_is_only_taken_if_the_last_is_still_broken() -> void:
	_empty_folder()
	var header: Dictionary = {"mode": "normal", "game": 1, "block_names": [], "class": "mage", "play_time": 60.0}
	for wood: int in [1, 2]:
		SaveGame.write(1, header, {"wood": wood})
	var last: PackedByteArray = FileAccess.get_file_as_bytes(SaveGame.path(1))
	_store(SaveGame.path(1), PackedByteArray([7]))
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	_store(SaveGame.path(1), last)
	_click(menu, "Vorigen Stand laden")
	assert_array([SaveGame.read(1)["wood"], SaveGame.read(1, SaveGame.PREVIOUS)["wood"]]).is_equal([2, 1])
	assert_array(DirAccess.get_files_at(SaveGame.dir)).has_size(2)  # nichts beiseitegelegt
	assert_array(_texts(menu, "Button")).contains(["Weiterspielen"])
	assert_str(menu._panel.foot.text).starts_with("Auf dem Platz hat sich gerade etwas geändert.")


## Der letzte Stand stammt aus einer neueren Fassung des Spiels: Der vorige lässt sich trotzdem laden, der neuere bleibt sichtbar.
func test_menu_offers_the_previous_save_if_the_last_is_from_another_version() -> void:
	_empty_folder()
	var header: Dictionary = {"mode": "normal", "game": 1, "block_names": [], "class": "mage", "play_time": 60.0}
	SaveGame.write(1, header, {"wood": 1})
	SaveGame.write(1, header.merged({"mode": "gone"}, true), {"wood": 2})
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_cards(menu)).contains(["Der letzte Spielstand ist nicht ladbar: Den Spielmodus gibt es nicht mehr. Der vorige ist noch da:"])
	_click(menu, "Vorigen Stand laden")
	assert_bool(GameSession.load_save).is_true()
	assert_array(_woods()).is_equal([1, 0, 2])
	_forget_choice(menu)


func _click(menu: MainMenu, text: String) -> void:
	for button: Button in menu.find_children("*", "Button", true, false):
		if button.text == text:
			button.pressed.emit()
			return
	fail("Diesen Knopf gibt es nicht: " + text)


## Was im Fenster steht, ohne Tuch und Fußzeile.
func _texts(menu: Control, type: String) -> Array:
	return (menu._page if menu is MainMenu else menu).find_children("*", type, true, false).map(func(node: Control) -> String: return node.text) \
		.filter(func(text: String) -> bool: return not text.is_empty())


## Was auf den Karten steht, je Stand eine Zeile: „Platz 1 | Magier, Stufe 3 | Normal · Gegner: Mittel · 1 min | gestern“.
func _cards(parent: Node) -> Array:
	var result: Array = []
	for card: SaveCard in parent.find_children("*", "SaveCard", true, false):
		for row: Node in card.box.get_children():
			result.append(" | ".join(([row] if row is Label else row.find_children("*", "Label", true, false)).map(func(label: Label) -> String: return label.text)))
	return result


## Das Menü muss gleich weg, sonst startet die Welt.
func _forget_choice(menu: MainMenu) -> void:
	menu.free()
	GameSession.slot = 0
	GameSession.load_save = false
	GameSession.class_id = ""
	GameSession.world_seed = 0


## Neues Spiel auf belegtem Platz: Das alte steht daneben und lässt sich laden. Wer es nimmt, tauscht die beiden. Erst vor einem
## dritten Spiel wird gewarnt, welches verloren geht.
func test_menu_offers_the_game_from_before_a_new_one() -> void:
	_empty_folder()
	var old: Dictionary = {"mode": "normal", "block_names": [], "class": "mage", "level": 3, "play_time": 2640.0, "saved_at": "gestern"}
	SaveGame.write(1, old, {"wood": 44})
	SaveGame.write(1, old.merged({"game": 5, "class": "warrior", "level": 1, "play_time": 5.0, "saved_at": "heute"}, true), {"wood": 0})
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_cards(menu)).contains(["Platz 1 | Krieger, Stufe 1 | Normal · Gegner: Mittel · 0 min | heute",
		"Voriges Spiel: Magier, Stufe 3 | Normal · Gegner: Mittel · 44 min · gestern"])
	var both: Array = ["Löschen", "Neues Spiel", "Weiterspielen", "Voriges Spiel laden", "Neues Spiel", "Neues Spiel"]
	assert_array(_texts(menu, "Button")).is_equal(both)
	DirAccess.make_dir_absolute(SaveGame.replaced_path(1))  # so scheitert das Umbenennen
	_click(menu, "Voriges Spiel laden")
	DirAccess.remove_absolute(SaveGame.replaced_path(1))
	assert_str(menu._panel.foot.text).starts_with("Das hat nicht geklappt.")
	assert_array(_woods()).is_equal([0, 0, 44])
	_click(menu, "Voriges Spiel laden")  # die Liste ist neu aufgebaut, zeigt aber dasselbe
	assert_array([GameSession.slot, GameSession.load_save, GameSession.class_id]).is_equal([1, true, "mage"])
	_forget_choice(menu)
	assert_array(_woods()).is_equal([44, 0, 0])
	assert_dict(SaveGame.read_header(1, SaveGame.OTHER_GAME)).contains_key_value("class", "warrior")
	menu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_texts(menu, "Button")).is_equal(both)
	menu._show_modes(1)
	assert_str(_texts(menu, "Label")[1]).starts_with("Achtung: ")
	assert_str(_texts(menu, "Label")[2]).is_equal("Voriges Spiel – Normal · Gegner: Mittel · Krieger, Stufe 1 · 0 min · heute")
	menu._show_modes(2)  # auf einem leeren Platz gibt es nichts zu warnen und nichts zu versprechen
	assert_str(_texts(menu, "Label")[1]).is_equal(GameData.load_json(GameData.MODES_PATH).values()[0]["name"])  # gleich der erste Modus


## Kopfdaten eines Stands. newer: Eine neuere Fassung hat ihn gespeichert, sie kennt einen Block mehr.
func _header(game: int, hours: int, newer: bool = false) -> Dictionary:
	return {"mode": "normal", "game": game, "class": "mage", "level": 3, "play_time": hours * 3600.0, "saved_at": "heute", "game_version": "0.1",
		"block_names": WorldAccess.block_names(GameData.load_json(GameData.BLOCKS_PATH)) + ["new"] if newer else []}


func _line(hours: int) -> String:
	return "Normal · Gegner: Mittel · Magier, Stufe 3 · %d Std 0 min · heute" % hours


func _on_card(hours: int) -> String:
	return "Magier, Stufe 3 | Normal · Gegner: Mittel · %d Std 0 min | heute" % hours


## Neue Gebäude oder Leute stehen nicht in den Kopfdaten: Eine ältere Fassung lädt den Stand, und beim nächsten Speichern fehlen sie. Der
## letzte Stand jeder Fassung bleibt deshalb liegen, egal wie oft danach gespeichert wird.
func test_the_last_save_of_every_version_is_kept() -> void:
	_empty_folder()
	for step: Array in [["0.2", 1], ["0.2", 2], ["0.1", 3], ["0.1", 4], ["0.1", 5], ["0.2", 6], ["0.2", 7], ["0.2", 8]]:
		SaveGame.write(1, _header(1, step[1]).merged({"game_version": step[0]}, true), {"wood": step[1]})
	assert_array(_all_woods()).is_equal([2, 5, 7, 8])


## Jemand startet noch einmal eine ältere Fassung: Den letzten Stand kann sie nicht laden, den davor schon. Beginnt er dort ein neues
## Spiel, steht vorher da, was verschwindet, der neuere bleibt sichtbar, und auch nach noch einem Spiel sind beide nicht gelöscht.
func test_new_game_over_a_save_from_a_newer_version() -> void:
	_empty_folder()
	SaveGame.write(1, _header(1, 10), {"wood": 10})
	SaveGame.write(1, _header(1, 11, true), {"wood": 11})
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	menu._show_modes(1)
	assert_str(_texts(menu, "Label")[1]).starts_with("Achtung: ")
	assert_str(_texts(menu, "Label")[2]).is_equal("Voriger Stand – " + _line(10))
	SaveGame.write(1, _header(2, 1), {"wood": 1})
	menu._show_slots()
	assert_array(_cards(menu)).contains(["Platz 1 | " + _on_card(1), "Voriges Spiel: Nicht ladbar | Stammt aus einer neueren Spielversion"])
	assert_array(_texts(menu, "Button")).is_equal(["Löschen", "Neues Spiel", "Weiterspielen", "Neues Spiel", "Neues Spiel"])
	SaveGame.write(1, _header(2, 2), {"wood": 2})
	menu._show_modes(1)
	assert_str(_texts(menu, "Label")[1]).starts_with("Achtung: ")
	assert_str(_texts(menu, "Label")[2]).is_equal("Voriges Spiel – nicht ladbar: Stammt aus einer neueren Spielversion")
	SaveGame.write(1, _header(3, 3), {"wood": 3})
	SaveGame.write(1, _header(3, 4), {"wood": 4})
	assert_array(_all_woods()).is_equal([2, 3, 4, 10, 11])


## Auch eine Klasse, die es hier nicht gibt, verrät die neuere Fassung. Der Stand lädt nicht, statt eine andere Klasse zu verlangen.
func test_a_save_with_an_unknown_class_cannot_be_played() -> void:
	_empty_folder()
	SaveGame.write(1, _header(1, 1).merged({"class": "future_class"}, true), {"wood": 1})
	var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
	add_child(menu)
	menu._show_slots()
	assert_array(_cards(menu)).contains(["Platz 1 | Nicht ladbar | Stammt aus einer neueren Spielversion"])
	assert_array(_texts(menu, "Button")).is_equal(["Löschen", "Neues Spiel", "Neues Spiel", "Neues Spiel"])


## Der letzte Stand ist aus einer neueren Fassung, der vorige lädt. Wer ihn nimmt, sieht den neueren danach als voriges Spiel. Liegt dort
## schon ein anderes, steht vorher da, dass er vom Startbildschirm verschwindet. Bei einem kaputten steht das nicht: Er ist nichts mehr wert.
func test_menu_says_if_the_last_save_disappears_for_the_previous_one() -> void:
	for other: bool in [false, true]:
		_empty_folder()
		if other:
			SaveGame.write(1, _header(2, 1), {"wood": 1})
		SaveGame.write(1, _header(1, 2), {"wood": 2})
		SaveGame.write(1, _header(1, 3, true), {"wood": 3})
		var content: PackedByteArray = FileAccess.get_file_as_bytes(SaveGame.path(1))
		_store(SaveGame.path(1), PackedByteArray([7]))
		var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
		add_child(menu)
		menu._show_slots()
		assert_str(_cards(menu)[0]).is_equal("Der letzte Spielstand ist beschädigt oder fehlt. Der vorige ist noch da:")
		_store(SaveGame.path(1), content)
		menu._show_slots()
		assert_str(_cards(menu)[0]).is_equal("Der letzte Spielstand ist nicht ladbar: Stammt aus einer neueren Spielversion. "
			+ ("Er steht nicht mehr hier, sobald du den vorigen lädst:" if other else "Der vorige ist noch da:"))
		_click(menu, "Vorigen Stand laden")
		_forget_choice(menu)
		assert_array(_woods()).is_equal([2, 0, 1 if other else 3])
		assert_array(_all_woods()).is_equal([1, 2, 3] if other else [2, 3])


## Ein zweites Fenster ändert den Platz, nachdem dieses dort „Neues Spiel“ gewählt hat. Die Rückfrage nennt beide Spiele: das letzte und
## das, was danach nicht mehr auf dem Startbildschirm steht. Auch dessen Datei bleibt.
func test_question_names_the_game_that_disappears() -> void:
	var other_window := func(action: Callable) -> void:
		var mine: Array = [SaveGame._known.duplicate(), SaveGame._own.duplicate()]
		action.call()
		SaveGame._known = mine[0]
		SaveGame._own = mine[1]
	var new_game := func() -> void: SaveGame.write(1, _header(2, 2), {"wood": 2})
	var swap := func() -> void: SaveGame.take(1, SaveGame.OTHER_GAME)
	# was schon da liegt -> was das zweite Fenster tut -> Stunden im letzten Stand und in dem, der verschwindet (0 = keiner)
	for case: Array in [[[10], [new_game], 2, 10], [[5, 10], [swap], 5, 10], [[10], [new_game, swap], 10, 2],
			[[3], [new_game], 2, 0]]:  # der ältere Stand des laufenden Spiels selbst: Der kommt durch das Speichern ja wieder dorthin
		_empty_folder()
		for hours: int in case[0]:
			SaveGame.write(1, _header(hours, hours), {"wood": hours})
		SaveGame.remember(1)
		other_window.call(func() -> void: for action: Callable in case[1]: action.call())
		assert_str(SaveGame.other_save(1)).override_failure_message(str(case)).is_not_empty()
		GameSession.slot = 1
		var window: OverwriteWindow = auto_free(OverwriteWindow.new())
		add_child(window)
		var mine: Dictionary = _header(3, 4)
		var content: PackedByteArray = SaveGame.pack(mine, {"wood": 4})
		window._build(mine, false, false)
		GameSession.slot = 0
		var texts: Array = _texts(window._frame.body, "Label")
		assert_array(_cards(window)).is_equal(["Platz 1 | " + _on_card(case[2]), "Dieses Spiel | " + _on_card(4)])
		assert_str(texts[-1]).is_equal("Voriges Spiel – " + _line(case[3]) if case[3] > 0 else "heute")
		SaveGame.store(1, content)  # „Überschreiben“
		assert_str(SaveGame.other_save(1)).is_empty()
		assert_array(_woods()).is_equal([4, 0, case[2]])
		assert_array(_all_woods()).contains(case[0])


## Alle Lagen eines Platzes und jeder Knopf, danach zweimal gespeichert. Beim neuen Spiel stimmt die Ansage: Genau das Genannte
## verschwindet vom Startbildschirm. Und von jedem Spiel und jeder Fassung liegt der weiteste Stand noch in einer Datei.
func test_nothing_disappears_unannounced() -> void:
	var saves: Dictionary = {"": PackedByteArray(), "kaputt": PackedByteArray([7, 0, 0, 0])}
	for game: int in [1, 2]:
		for hours: int in [1, 2, 3]:
			for kind: String in ["", "neu", "anders"]:  # „neu“ lädt nicht, „anders“ ist eine andere Fassung mit denselben Blöcken
				_empty_folder()
				SaveGame.write(1, _header(game, hours, kind == "neu").merged({"game_version": "0.2" if kind == "anders" else "0.1"}, true), {"wood": game * 10 + hours})
				saves["%d/%d%s" % [game, hours, kind]] = FileAccess.get_file_as_bytes(SaveGame.path(1))
	var modes: Dictionary = GameData.load_json(GameData.MODES_PATH)
	var classes: Dictionary = GameData.load_json(GameData.CLASSES_PATH)["classes"]
	var difficulties: Dictionary = GameData.load_json(GameData.DIFFICULTIES_PATH)
	# Welche Fächer der Startbildschirm zeigt. Dass der letzte Stand kaputt ist, sagt er, auch wenn der danach verschwindet.
	var shown := func() -> Array: return [SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME].filter(func(which: int) -> bool:
		return [not SaveGame.read_header(1).is_empty(), MainMenu._shows_previous(1, [], modes), FileAccess.file_exists(SaveGame.other_game_path(1))][which])
	var bytes := func(which: int) -> PackedByteArray: return FileAccess.get_file_as_bytes(SaveGame._file(1, which))
	var tried: int = 0
	for last: String in ["", "kaputt", "1/2", "1/2neu", "1/2anders", "2/2"]:
		for previous: String in ["", "kaputt", "1/1", "1/1neu", "1/1anders", "1/3", "2/1"]:
			for other: String in ["", "kaputt", "1/1", "1/3", "1/3neu", "1/3anders", "2/3", "2/3neu"]:
				for button: int in [-1, SaveGame.LAST, SaveGame.PREVIOUS, SaveGame.OTHER_GAME]:  # -1 = „Neues Spiel“
					var case: String = "letzter %s, voriger %s, voriges Spiel %s, Knopf %d" % [last, previous, other, button]
					_empty_folder()
					for i: int in 3:
						if not [last, previous, other][i].is_empty():
							_store(SaveGame._file(1, i), saves[[last, previous, other][i]])
					var before: Array = _all_heads()
					if button >= 0 and (not SaveGame.slot_problem(1, [], modes, button).is_empty() or not button in shown.call()):
						continue
					tried += 1
					var header: Dictionary = _header(3, 0)
					if button >= 0:
						assert_bool(button == SaveGame.LAST or SaveGame.take(1, button)).override_failure_message(case).is_true()
						header = SaveGame.read_header(1).merged({"game_version": "0.1"}, true)
					SaveGame.remember(1)
					var announced: String = MainMenu.displaced_text(1, {}, [], modes, classes, difficulties)  # wie „Neues Spiel“
					var gone: Array = shown.call().map(func(which: int) -> Array: return [bytes.call(which),
						["", "Voriger Stand – ", "Voriges Spiel – "][which]
						+ MainMenu.save_text(SaveGame.read_header(1, which), modes, classes, difficulties, SaveGame.slot_problem(1, [], modes, which))])
					for save: int in 2:
						SaveGame.write(1, header.merged({"play_time": float(header["play_time"]) + 60.0}, true), {"wood": 99})
						if button < 0 and save == 0:
							var still: Array = shown.call().map(func(which: int) -> PackedByteArray: return bytes.call(which))
							gone = gone.filter(func(entry: Array) -> bool: return not entry[0] in still).map(func(entry: Array) -> String: return entry[1])
							assert_str(announced).override_failure_message("%s: angekündigt „%s“, verschwunden %s" % [case, announced, gone]).is_equal("\n".join(gone))
							# Ohne Warnung verspricht der Startbildschirm: Das Spiel, das hier liegt, steht dann als voriges da.
							assert_bool(not announced.is_empty() or before.is_empty() or not SaveGame.read_header(1, SaveGame.OTHER_GAME).is_empty()) \
								.override_failure_message(case).is_true()
					var after: Array = _all_heads()
					for head: Array in before:
						assert_bool(after.any(func(entry: Array) -> bool: return entry[0] == head[0] and entry[1] == head[1] and entry[2] >= head[2])) \
							.override_failure_message("%s: %s ist weg, übrig %s" % [case, head, after]).is_true()
	assert_int(tried).is_greater(300)


## Spiel, Fassung und Spielzeit jeder heilen Datei im Ordner.
func _all_heads() -> Array:
	return Array(DirAccess.get_files_at(SaveGame.dir)).map(func(file: String) -> Array: return SaveGame._load(SaveGame.dir.path_join(file))) \
		.filter(func(parts: Array) -> bool: return not parts.is_empty()) \
		.map(func(parts: Array) -> Array: return [parts[0]["game"], [parts[0]["block_names"], parts[0]["game_version"]], parts[0]["play_time"]])


## Ein zweites Fenster hat den Platz geändert, seit die Liste da steht: Dann lädt kein Knopf den neuen Stand mit der alten Klasse.
func test_menu_never_loads_something_else_than_it_shows() -> void:
	_empty_folder()
	var shown: Dictionary = {"mode": "normal", "block_names": [], "class": "mage", "play_time": 2640.0}
	SaveGame.write(1, shown.duplicate(), {"wood": 1})
	SaveGame.write(1, shown.merged({"game": 5}), {"wood": 2})
	for click: Array in [["Weiterspielen", [6, 7]], ["Voriges Spiel laden", [8, 9]]]:
		var menu: MainMenu = auto_free(load("res://scenes/menu.tscn").instantiate())
		add_child(menu)
		menu._show_slots()
		for game: int in click[1]:
			SaveGame.write(1, shown.merged({"game": game, "class": "warrior"}, true), {"wood": 3})
		_click(menu, click[0])
		assert_str(menu._panel.foot.text).starts_with("Auf dem Platz hat sich gerade etwas geändert.")
		assert_bool(GameSession.load_save).is_false()
		menu.free()


func test_failed_write_keeps_the_old_save() -> void:
	SaveGame.write(1, {"mode": "normal"}, {"wood": 5})
	DirAccess.make_dir_absolute(SaveGame.path(1) + ".tmp")  # so lässt sich die Zwischendatei nicht anlegen
	assert_bool(SaveGame.write(1, {"mode": "normal"}, {"wood": 6})).is_false()
	DirAccess.remove_absolute(SaveGame.path(1) + ".tmp")
	assert_int(SaveGame.read(1)["wood"]).is_equal(5)


func test_finished_temp_file_is_used_when_the_save_is_missing() -> void:
	SaveGame.write(1, {"mode": "normal"}, {"wood": 5})
	DirAccess.rename_absolute(SaveGame.path(1), SaveGame.path(1) + ".tmp")  # Absturz zwischen Löschen und Verschieben
	assert_int(SaveGame.read(1)["wood"]).is_equal(5)
	assert_bool(FileAccess.file_exists(SaveGame.path(1))).is_true()


func test_pause_menu_stops_the_game_while_open() -> void:
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	menu.open()
	assert_bool(get_tree().paused).is_true()
	menu.close()
	var still_paused: bool = get_tree().paused
	get_tree().paused = false  # bliebe es angehalten, hinge der ganze Testlauf
	assert_bool(still_paused).is_false()


## Der Knopf im Esc-Menü geht alle Schwierigkeitsgrade durch; ohne Gegner gibt es ihn nicht.
func test_pause_menu_changes_the_difficulty() -> void:
	var menu: PauseMenu = auto_free(PauseMenu.new())
	add_child(menu)
	var actions: Array[String] = []
	menu.chosen.connect(func(action: String) -> void: actions.append(action))
	var names: Array[String] = []
	for i: int in 4:
		names.append(menu._difficulty.text.trim_prefix("Schwierigkeitsgrad: "))
		menu._difficulty.pressed.emit()
	assert_array(names).is_equal(["Mittel", "Schwer", "Leicht", "Mittel"])
	assert_array(actions).is_equal(["difficulty", "difficulty", "difficulty", "difficulty"])
	GameSession.difficulty_id = GameSession.DEFAULT_DIFFICULTY
	GameSession.mode_id = "endless_peaceful"
	menu = auto_free(PauseMenu.new())
	add_child(menu)
	GameSession.mode_id = "normal"
	assert_object(menu._difficulty).is_null()


func test_problem_tells_why_a_save_cannot_be_loaded() -> void:
	var good: Dictionary = {"version": SaveGame.VERSION, "mode": "normal", "block_names": BLOCKS}
	assert_str(SaveGame.problem(good, BLOCKS, MODES)).is_empty()
	assert_str(SaveGame.problem(good, BLOCKS + ["marble"], MODES)).is_empty()  # neuer Block am Ende: Nummern bleiben
	assert_str(SaveGame.problem({}, BLOCKS, MODES)).is_not_empty()
	assert_str(SaveGame.problem(good.merged({"version": SaveGame.VERSION + 1}, true), BLOCKS, MODES)).contains("Spielversion")
	assert_str(SaveGame.problem(good.merged({"mode": "gone"}, true), BLOCKS, MODES)).contains("Spielmodus")
	assert_str(SaveGame.problem(good, ["dirt", "stone", "grass"], MODES)).contains("Blöcken")  # umsortiert: Nummern stimmen nicht mehr
	assert_str(SaveGame.problem(good, ["dirt"], MODES)).contains("Blöcken")
	assert_str(SaveGame.problem(good, ["stone", "dirt"], MODES)).contains("neueren Spielversion")  # hat einen Block mehr als dieses Spiel
	assert_str(SaveGame.problem(good.merged({"class": "future_class"}), BLOCKS, MODES)).contains("neueren Spielversion")
	assert_str(SaveGame.problem(good.merged({"world": {"version": 2}}), BLOCKS, MODES)).is_empty()
	assert_str(SaveGame.problem(good.merged({"world": {"version": 3}}), BLOCKS, MODES)).contains("neueren Spielversion")  # diese Welt baut hier niemand
	for class_id: String in ["mage", ""]:  # "" = von früher, da gab es noch keine
		assert_str(SaveGame.problem(good.merged({"class": class_id}), BLOCKS, MODES)).is_empty()


func test_play_time_and_slot_text() -> void:
	assert_str(SaveGame.play_time_text(59.0)).is_equal("0 min")
	assert_str(SaveGame.play_time_text(42 * 60.0 + 5.0)).is_equal("42 min")
	assert_str(SaveGame.play_time_text(3900.0)).is_equal("1 Std 5 min")
	var header: Dictionary = {"mode": "normal", "play_time": 2520.0, "saved_at": "17.12.2026 14:03"}  # ohne Klasse: von früher
	assert_str(MainMenu.save_text(header, MODES, {}, {})).is_equal("Normal · 42 min · 17.12.2026 14:03")
	assert_str(MainMenu.save_text(header, MODES, {}, {}, "Zu alt")).is_equal("nicht ladbar: Zu alt")
	var difficulties: Dictionary = {"medium": {"name": "Mittel"}, "hard": {"name": "Schwer"}}
	var parent: Node = auto_free(Node.new())
	var card := SaveCard.new(MODES, {}, difficulties)
	parent.add_child(card)
	card.add_save("Platz 1", header, "")
	assert_array(_cards(parent)).is_equal(["Platz 1 | Normal · Gegner: Mittel | 42 min | 17.12.2026 14:03"])
	for age: Variant in [3, "3"]:  # das zweite steht in keinem Stand, den das Spiel schreibt
		card.add_save("Platz 2", header.merged({"age": age}), "")
	assert_array(_cards(parent).slice(1)).is_equal(["Platz 2 | Eisenzeit | Normal · Gegner: Mittel | 42 min | 17.12.2026 14:03", "Platz 2 | Normal · Gegner: Mittel | 42 min | 17.12.2026 14:03"])
	assert_str(MainMenu.save_text(header, MODES, {}, difficulties)).contains(" · Gegner: Mittel · ")  # Stand von früher
	header["difficulty"] = "hard"
	assert_str(MainMenu.save_text(header, MODES, {}, difficulties)).contains(" · Gegner: Schwer · ")
	assert_str(MainMenu.save_text(header, {"normal": {"enemy": false}}, {}, difficulties)).not_contains("Gegner")


func test_inventory_comes_back() -> void:
	var inv := Inventory.new(ITEMS, 2, 2)
	inv.add("wood", 70)
	inv.add("axe", 1)
	inv.set_enchantment(2, "sharp", 2)
	inv.add("coat", 1)
	inv.swap_armor(3)
	inv.select(1)
	inv.grid[4] = {"item": "wood", "count": 3}  # lag beim Speichern noch im Raster bzw. am Mauszeiger
	inv.hand = {"item": "axe", "count": 1}
	var state: Dictionary = inv.save_state()
	inv.remove_item("wood", 5)  # der Stand ist eine Kopie: spätere Änderungen wirken nicht hinein
	var loaded := Inventory.new(ITEMS, 2, 2)
	loaded.load_state(state)
	assert_dict(loaded.get_slot(0)).is_equal({"item": "wood", "count": 64})
	assert_dict(loaded.get_slot(1)).is_equal({"item": "wood", "count": 9})  # 6 und die 3 aus dem Raster
	assert_dict(loaded.get_slot(2)).is_equal({"item": "axe", "count": 1, "enchantments": {"sharp": 2}})
	assert_dict(loaded.armor).is_equal({"item": "coat", "count": 1})
	assert_int(loaded.selected).is_equal(1)
	assert_dict(loaded.get_slot(3)).is_equal({"item": "axe", "count": 1})  # hing am Mauszeiger: liegt wieder im Inventar
	assert_dict(loaded.grid[4]).is_empty()  # das Fenster ist nach dem Laden zu, also liegt dort nichts mehr
	assert_dict(loaded.hand).is_empty()
	state.erase("grid")  # ältere Spielstände kennen Raster und Hand nicht
	state.erase("hand")
	loaded.load_state(state)
	assert_dict(loaded.grid[4]).is_empty()
	assert_dict(loaded.hand).is_empty()
	# Was es nicht mehr gibt, bleibt weg; ein kleineres Inventar nimmt, was hineinpasst.
	var smaller := Inventory.new({"wood": {"stack_size": 64}}, 2, 0)
	smaller.load_state(inv.save_state())
	assert_int(smaller.count("wood")).is_equal(68)  # 65 in den Feldern und die 3 aus dem Raster
	assert_dict(smaller.hand).is_empty()  # die Axt gibt es dort nicht
	assert_dict(smaller.armor).is_empty()
	loaded.load_state({})  # leerer Stand: leeres Inventar statt Absturz
	assert_int(loaded.count("wood")).is_equal(0)


func test_research_comes_back() -> void:
	var research := Research.new({}, {}, {})
	research.age = 2
	research.points = 37.5
	research.researched["fire"] = true
	research.reached["first_flint"] = true
	var loaded := Research.new({}, {}, {})
	loaded.load_state(research.save_state())
	assert_int(loaded.age).is_equal(2)
	assert_float(loaded.points).is_equal(37.5)
	assert_dict(loaded.researched).is_equal({"fire": true})
	assert_dict(loaded.reached).is_equal({"first_flint": true})


func _barracks(as_site: bool) -> Building:
	var building: Building = auto_free(BuildMode.BUILDING_SCENE.instantiate())
	add_child(building)
	building.setup("barracks", BARRACKS, Vector3i(3, 5, -7), as_site)
	return building


func test_building_site_and_queue_come_back() -> void:
	var site: Building = _barracks(true)
	site.add_work(8.0)  # 40 % gebaut
	site.take_damage(100.0)
	site.train_queue.append("clubman")
	site.train_queue.append("clubman")
	site._train_time = 4.0
	var state: Dictionary = site.save_state()
	assert_str(state["id"]).is_equal("barracks")
	assert_that(state["origin"]).is_equal(Vector3i(3, 5, -7))
	var loaded: Building = _barracks(true)
	loaded.load_state(state)
	assert_float(loaded.progress).is_equal_approx(0.4, 0.001)
	assert_bool(loaded.is_finished()).is_false()
	assert_float(loaded.health).is_equal(300.0)
	assert_array(loaded.train_queue).is_equal(["clubman", "clubman"])
	assert_float(loaded.train_seconds_left(UNITS)).is_equal(6.0)
	loaded.add_work(12.0)  # der Rest wird ganz normal fertig gebaut
	assert_bool(loaded.is_finished()).is_true()
	# Leben ist ein Anteil: Hält das Gebäude inzwischen mehr aus, bleibt heil heil und halb halb.
	var tougher: Dictionary = BARRACKS.merged({"health": 4000.0, "worth": 400.0}, true)
	for saved: Dictionary in [{"health": 300.0, "max_health": 400.0}, {"health": 300.0}]:  # der zweite wie früher, ohne volles Leben
		var stronger: Building = _barracks(true)
		stronger.setup("barracks", tougher, Vector3i.ZERO)
		stronger.load_state(saved)
		assert_float(stronger.health).is_equal(3000.0)
	# Ein fertiges Gebäude bleibt fertig, auch wenn es beim Laden erst als Baustelle entsteht.
	var done: Building = _barracks(true)
	done.load_state(_barracks(false).save_state())
	assert_bool(done.is_finished()).is_true()


func _unit(unit_id: String, job: String, village: Village) -> Villager:
	var unit: Villager = auto_free(load("res://scenes/units/villager.tscn").instantiate())
	add_child(unit)
	unit.unit_id = unit_id
	unit.setup(GameData.load_json(GameData.UNITS_PATH)[unit_id], job, null, village)
	return unit


func _reloaded(unit: Villager, leader: Node3D) -> Villager:
	var state: Dictionary = unit.save_state()
	var loaded: Villager = _unit(String(state["id"]), String(state["job"]), unit.village)
	loaded.global_position = state["position"]
	loaded.load_state(state, leader)
	return loaded


func test_unit_keeps_health_load_and_order() -> void:
	var village := Village.new(10)
	var leader: Node3D = auto_free(Node3D.new())
	add_child(leader)
	var free: Villager = _unit("gatherer", "stone", village)
	free.global_position = Vector3(4, 2, -6)
	free.carried = {"stone": 7}
	free.take_damage(5.0)
	var loaded: Villager = _reloaded(free, leader)
	assert_vector(loaded.global_position).is_equal(Vector3(4, 2, -6))
	assert_str(loaded.job).is_equal("stone")
	assert_dict(loaded.carried).is_equal({"stone": 7})
	assert_float(loaded.health).is_equal(free.health)
	assert_bool(loaded.is_ordered()).is_false()  # wer frei war, entscheidet weiter selbst

	var waiting: Villager = _unit("gatherer", "wood", village)
	waiting.order_stop()
	loaded = _reloaded(waiting, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded.is_idle()).is_true()

	var follower: Villager = _unit("clubman", "", village)
	follower.order_follow(leader)
	loaded = _reloaded(follower, leader)
	assert_bool(loaded.is_following()).is_true()

	# Mitten im Kampf gespeichert: nach dem Laden folgt er wieder, statt stehen zu bleiben.
	var fighter: Villager = _unit("clubman", "", village)
	fighter.order_follow(leader)
	fighter._attack(leader, Villager.State.FOLLOW)
	assert_bool(_reloaded(fighter, leader).is_following()).is_true()
	follower.release()  # X: ein Soldat folgt trotzdem weiter – also auch nach dem Laden
	assert_bool(follower.is_following()).is_true()
	assert_bool(_reloaded(follower, leader).is_following()).is_true()

	var worker: Villager = _unit("gatherer", "wood", village)
	worker.order_work("wood", Vector3i(20, 3, 9))
	loaded = _reloaded(worker, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded._has_work_center).is_true()
	assert_vector(loaded._work_center).is_equal(Vector3(20, 3, 9))
	assert_bool(loaded.is_idle()).is_false()  # er arbeitet weiter, statt herumzustehen

	# Ein Soldat, der gerade auf Befehl zu einem Punkt lief, wartet nach dem Laden an Ort und Stelle.
	var walker: Villager = _unit("clubman", "", village)
	walker.order_move(Vector3(30, 0, 0))
	loaded = _reloaded(walker, leader)
	assert_bool(loaded.is_ordered()).is_true()
	assert_bool(loaded.is_idle()).is_true()


func test_enemy_clock_and_raid_come_back() -> void:
	var village := Village.new(10)
	village.research = Research.new({}, {}, {})
	var soldiers: Array[Villager] = [_unit("clubman", "", village), _unit("clubman", "", village), _unit("clubman", "", village)]
	village.units.assign(soldiers)
	var config: Dictionary = {"attack": {"first_after": 1200.0, "size": 3}}
	var ai: AiVillage = auto_free(AiVillage.new())
	ai.configure(village, config, {}, UNITS, ITEMS)
	ai._started = true
	ai._time = 1500.0
	ai._next_attack = 1740.0
	ai._attack_size = 5
	ai._raiding = true
	village.raid = [soldiers[2], soldiers[0]]
	var loaded: AiVillage = auto_free(AiVillage.new())
	loaded.configure(village, config, {}, UNITS, ITEMS)
	var state: Dictionary = ai.save_state()
	village.raid.clear()
	loaded.load_state(state)
	assert_bool(loaded._started).is_true()  # sonst stellt es ein zweites Start-Lager hin
	assert_float(loaded._time).is_equal(1500.0)
	assert_float(loaded._next_attack).is_equal(1740.0)  # nicht wieder die Schonfrist vom Anfang
	assert_int(loaded._attack_size).is_equal(5)
	assert_bool(loaded._raiding).is_true()
	assert_array(village.raid).is_equal([soldiers[2], soldiers[0]])
	# Spielstand von früher: dort stand während eines Angriffs noch kein spätestes Ende – er läuft trotzdem weiter.
	loaded.load_state(state.merged({"next_attack": 1490.0}, true))
	assert_float(loaded._next_attack).is_equal(1500.0 + 3.0 * 240.0)
	loaded.load_state(state.merged({"next_attack": 1490.0, "raiding": false, "raid": []}, true))
	assert_float(loaded._next_attack).is_equal(1490.0)  # läuft keiner, ist der nächste einfach fällig
	# Nach einer Daten-Änderung können die Plätze verrutschen: ein Sammler kommt nie in den Trupp.
	village.units[0] = _unit("gatherer", "wood", village)
	loaded.load_state(state)
	assert_array(village.raid).is_equal([soldiers[2]])
	village.units.clear()


## Blockwelt ohne Gelände, die nur den Generator für die Bäume braucht.
class TreeWorld extends WorldAccess:
	func _init(terrain: VoxelTerrain) -> void:
		super(terrain, null, {}, WorldGenerator.new())


func test_forest_remembers_growing_trees() -> void:
	var world := TreeWorld.new(auto_free(VoxelTerrain.new()))
	var tree: Dictionary = {}
	for cell: int in 100:
		tree = world.generator.tree_in_cell(cell, 0)
		if not tree.is_empty():
			break
	var base: Vector3i = tree["base"]
	var forest: Forest = auto_free(Forest.new())
	forest.setup(world, Village.new(5), {})
	forest._left[base] = 42.0
	world.growing_trees[base] = true
	var state: Dictionary = forest.save_state()
	state["left"][Vector3i(base.x, base.y, base.z + 1)] = 5.0  # hier sieht die Welt keinen Baum vor
	var loaded_world := TreeWorld.new(auto_free(VoxelTerrain.new()))
	var loaded: Forest = auto_free(Forest.new())
	loaded.setup(loaded_world, Village.new(5), {})
	loaded.load_state(state)
	assert_dict(loaded._left).is_equal({base: 42.0})
	assert_dict(loaded_world.growing_trees).is_equal({base: true})


func test_terrain_changes_come_back() -> void:
	var blocks: Dictionary = GameData.load_json(GameData.BLOCKS_PATH)
	var library: VoxelBlockyLibrary = BlockLibrary.build(blocks)
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library
	var generator := VoxelGeneratorFlat.new()
	generator.channel = VoxelBuffer.CHANNEL_TYPE
	generator.voxel_type = library.get_model_index_from_resource_name("dirt")
	generator.height = 2.0
	var terrain: VoxelTerrain = auto_free(VoxelTerrain.new())
	terrain.stream = WorldAccess.stream_with({})
	terrain.mesher = mesher
	terrain.generator = generator
	terrain.max_view_distance = 48
	add_child(terrain)
	var viewer := VoxelViewer.new()
	viewer.view_distance = 48
	terrain.add_child(viewer)
	var world := WorldAccess.new(terrain, library, blocks, WorldGenerator.new())
	var dug := Vector3i(-3, 1, 5)  # liegt im Abschnitt (-1, 0, 0): prüft auch negative Abschnitte
	var built := Vector3i(17, 4, 2)  # Abschnitt (1, 0, 0)
	for frame: int in 600:
		if world.is_loaded(dug) and world.is_loaded(built):
			break
		await get_tree().process_frame
	assert_str(world.block_at(dug)).is_equal("dirt")
	world.remove(dug)
	world.place(built, "stone")
	var sections: Dictionary = world.terrain_state()
	assert_array(sections.keys()).contains_exactly_in_any_order([Vector3i(-1, 0, 0), Vector3i(1, 0, 0)])
	# So kommt es aus der Datei zurück: in einem frischen Zwischenspeicher liegen genau diese Abschnitte.
	var stream: VoxelStreamMemory = WorldAccess.stream_with(sections)
	var buffer := VoxelBuffer.new()
	buffer.create(WorldAccess.SECTION, WorldAccess.SECTION, WorldAccess.SECTION)
	assert_int(stream.load_voxel_block(buffer, Vector3i(-1, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_FOUND)
	assert_int(buffer.get_voxel(13, 1, 5, VoxelBuffer.CHANNEL_TYPE)).is_equal(BlockLibrary.AIR_ID)  # x = -3 liegt im Abschnitt bei 13
	assert_int(buffer.get_voxel(13, 0, 5, VoxelBuffer.CHANNEL_TYPE)).is_equal(generator.voxel_type)
	assert_int(stream.load_voxel_block(buffer, Vector3i(1, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_FOUND)
	assert_int(buffer.get_voxel(1, 4, 2, VoxelBuffer.CHANNEL_TYPE)).is_equal(library.get_model_index_from_resource_name("stone"))
	assert_int(stream.load_voxel_block(buffer, Vector3i(0, 0, 0), 0)).is_equal(VoxelStream.RESULT_BLOCK_NOT_FOUND)  # unberührt
