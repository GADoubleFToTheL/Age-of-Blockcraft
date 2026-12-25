class Driver extends "res://_schau/helfer.gd":
	## Lautheit im Spiel: nimmt den fertigen Mischton auf (Hauptkanal, hinter dem Begrenzer, Regler auf Vorgabe) und misst ihn mit ffmpeg (ebur128).
	## „laut“ = die lautesten 0,4 Sekunden in LUFS, „im Mittel“ = die ganze Aufnahme, Spitze in dB (true peak). Jede Aufnahme liegt danach als WAV neben lauf.log.
	## Umgebung: TEIL (was gemessen wird, siehe run, Vorgabe alles außer „musik“ und „umgebung“), TOENE (Namen aus data/sounds.json mit Leerzeichen, Vorgabe alle), ABSTAND (Blöcke vor der Figur,
	## Vorgabe 3), SICHT=aussen (Taste V), KARTE (Zoom: Dorf und Gedränge aus der Kartenansicht hören statt aus der Figur). Läuft in Echtzeit, alles zusammen fünf Minuten:
	## EXTRA="--headless --max-fps 60" tools/schauen.sh ton tools/messen/ton.gd 600
	var _band := AudioEffectRecord.new()
	var _kopf: Node3D
	func _aufnehmen(titel: String, sekunden: float, los: Callable = Callable()) -> Array:
		_band.set_recording_active(true); await _f(2)
		if los.is_valid(): await los.call()
		await _sec(sekunden)
		_band.set_recording_active(false)
		var datei: String = ProjectSettings.globalize_path("res://%s.wav" % titel.to_snake_case().replace(" ", "_")); _band.get_recording().save_to_wav(datei)
		var aus: Array = []  # Stille davor und danach: sonst passt ein kurzer Ton in kein Messfenster
		OS.execute("ffmpeg", ["-hide_banner", "-nostats", "-i", datei, "-af", "adelay=400:all=1,apad=pad_dur=0.4,ebur128=peak=true", "-f", "null", "-"], aus, true)
		var laut: float = -120.0
		for m: RegExMatch in RegEx.create_from_string(" M:\\s*(-?[\\d.]+)").search_all(aus[0]): laut = maxf(laut, float(m.get_string(1)))
		var ende := RegEx.create_from_string("(?s)Summary.*I:\\s*(\\S+).*Peak:\\s*(\\S+)").search(aus[0])
		return [laut, "%-46s laut %6.1f  im Mittel %6.1f  Spitze %6.1f" % [titel, laut, float(ende.get_string(1)), float(ende.get_string(2).replace("-inf", "-120"))]]
	func _vorn(weit: float, seite: float = 0.0) -> Vector3:
		var k: Transform3D = _kopf.global_transform
		return k.origin - k.basis.z * weit + k.basis.x * seite

	## Jede Datei für sich, ohne zufällige Tonhöhe: „vorn“ aus ABSTAND Blöcken in der Welt, „am Ohr“ wie Sounds.ui (eigene Schüsse, Meldungen).
	func _einzeln() -> void:
		var n: Sounds = Sounds._get_node(); var zeilen: Array = []; var weit: float = float(OS.get_environment("ABSTAND")) if OS.get_environment("ABSTAND") != "" else 3.0
		for id: String in (OS.get_environment("TOENE").split(" ") if OS.get_environment("TOENE") != "" else PackedStringArray(n._sounds.keys())):
			var echt: Dictionary = n._sounds[id]
			for datei: String in echt["files"]:
				var nur: Dictionary = echt.duplicate(); nur.merge({"files": [datei], "pitch": 1.0, "stops_music": false}, true); n._sounds[id] = nur; n._streams.erase(id)
				for ort: String in (["vorn", "am Ohr"] if echt.has("range") else ["am Ohr"]):
					n._last.clear()
					zeilen.append(await _aufnehmen("%-7s%-19s%s" % [ort, id, datei], load(Sounds.path_of(datei)).get_length() + 0.25,
						func() -> void: if ort == "vorn": Sounds.at(id, _vorn(weit)) else: Sounds.ui(id)))
			n._sounds[id] = echt; n._streams.erase(id)
		zeilen.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("* == einzeln, vorn = aus %.0f Blöcken, lauteste zuerst" % weit)
		for z: Array in zeilen: print("* ", z[1])

	## 40 Leute hämmern ohne Pause in 3 bis 9 Blöcken Umkreis, dann schießt die Figur eine Rakete ab: Einschlag in 5 Blöcken, ein Haus stürzt ein, vier Leute fallen.
	func _gedraenge() -> void:
		var leute: Array = []
		for i: int in 40: leute.append([["hit_stone", "hit_wood", "hit_earth", "build"][i % 4], _vorn(3.0 + i % 7, i % 13 - 6.0), RefCounted.new(), Time.get_ticks_msec() + randi() % 400])
		var haemmern := func() -> void:
			for l: Array in leute: if Time.get_ticks_msec() > l[3]: Sounds.at(l[0], l[1], l[2])
		get_tree().process_frame.connect(haemmern); await _sec(1.0)
		print("* ", (await _aufnehmen("40 Leute hämmern", 6.0))[1])
		print("* ", (await _aufnehmen("40 Leute hämmern, Rakete schlägt ein", 4.0, func() -> void:
			await _sec(1.0); Sounds.ui("rocket"); await _sec(0.4); Sounds.at("explosion", _vorn(5.0)); Sounds.at("building_destroyed", _vorn(6.0, 2.0))
			for i: int in 4: Sounds.at("unit_died", _vorn(5.0, i - 1.5))))[1])
		get_tree().process_frame.disconnect(haemmern)

	func _haus(w: Node, id: String, x: int, z: int) -> void:
		var o := Vector3i(w._player.global_position.floor()); var data: Dictionary = w._buildings_data[id].duplicate(); data.erase("cost"); data.erase("spawns")
		w._on_building_placed(BuildMode.place(id, data, Vector3i(o.x + x, w._world_access.ground_y(o.x + x, o.z + z, o.y + 12, 30), o.z + z), w._village, null, w._world_access, w.get_node("Buildings"), id == "hut"))

	## Umgebung ohne Musik, wie das Spiel sie selbst wählt: am Start, acht Blöcke tiefer, neben einem Lager. Nacht und Portal werden von Hand gewählt.
	## „Naht“: je zwei Sekunden vor und nach dem Ende der Schleife.
	func _umgebung(w: Node, n: Sounds) -> void:
		var o: Vector3 = w._player.global_position; w._player.set_physics_process(false)
		for ort: Array in [["draußen", 0.0], ["unter Tage", -8.0], ["am Dorf", 0.0], ["Nacht", 0.0], ["Portal", 0.0]]:
			w._player.global_position = o + Vector3.UP * ort[1]
			if ort[0] == "am Dorf": _haus(w, "storehouse", 5, -8)
			if ort[0] in ["Nacht", "Portal"]:
				for t: Node in w.get_children(): if t is Timer: t.stop()
				Sounds.surround("night" if ort[0] == "Nacht" else "portal_hum")
			await _sec(6.0)
			print("* ", (await _aufnehmen("Umgebung %s (%s)" % [ort[0], n._around], 20.0))[1])
			n._loops[n._around].seek(n._loops[n._around].stream.get_length() - 2.0); await _aufnehmen("Naht " + n._around, 3.5)

	## Zwölf Leute arbeiten wirklich: Lager, Schmelze, Mühle, zwei Baustellen, Holz und Stein in der Nähe der Figur.
	func _dorf(w: Node) -> void:
		var o := Vector3i(w._player.global_position.floor()); var v: Village = w._village; v.unit_limit = 100
		for id: String in ["copper_ore", "tin_ore", "sulfur", "wood"]: v.add_stock(id, 900)
		for h: Array in [["storehouse", 5, -8], ["smelter", -4, -7], ["powder_mill", -10, -9], ["hut", 9, -3], ["hut", 14, -3]]:
			_haus(w, h[0], h[1], h[2])
		for i: int in 12:
			var x: int = o.x + (i % 6) * 2 - 5; var z: int = o.z - 4 - (i / 6) * 2
			w._add_unit(v, "gatherer", "wood" if i % 2 == 0 else "stone", Vector3(x + 0.5, w._world_access.ground_y(x, z, o.y + 12, 30) + 0.1, z + 0.5))
		await _sec(8.0)
		var zoom: String = OS.get_environment("KARTE")
		if zoom != "":
			_karte(w, zoom)
			for id: String in ["milestone", "level_up", "building_done", "unit_ready"]: Sounds._get_node()._sounds[id]["volume"] = -80.0  # sonst misst man nur sie statt der Arbeit
			await _sec(2.0)
		print("* ", (await _aufnehmen("Dorf, 12 Leute arbeiten, aus der " + ("Figur" if zoom == "" else "Karte, Zoom " + zoom), 25.0))[1])

	## Jedes Musikstück zwölf Sekunden ab seiner Mitte, dann ein Treffer im ruhigen Stück: fünf Sekunden ruhig, Kampf, nach 30 Sekunden wieder ruhig.
	func _musik(n: Sounds) -> void:
		for spieler: AudioStreamPlayer in [n._music, n._battle]:
			for stueck: String in n._tracks[spieler]:
				n._waiting[spieler] = [stueck]; n._battle_left = 20.0 if spieler == n._battle else 0.0; n._next_track(spieler)
				spieler.seek(spieler.stream.get_length() * 0.5); await _sec(2.5)
				print("* ", (await _aufnehmen("Musik " + stueck, 12.0))[1])
		n._battle_left = 0.0; await _sec(2.5); n._next_track(n._music); n._music.seek(40.0); await _sec(1.0)
		print("* ", (await _aufnehmen("Treffer, Kampf, wieder ruhig", 42.0, func() -> void: await _sec(5.0); Sounds.battle(_kopf.global_position)))[1])

	func _karte(w: Node, zoom: String) -> void:
		if not w._player._map_view.active: w._player._set_map_view(true)
		w._player._map_view._distance = float(zoom); w._player._map_view._place_camera()

	func run() -> void:
		var teile: String = OS.get_environment("TEIL") if OS.get_environment("TEIL") != "" else "einzeln gedraenge ruhe dorf"
		var w: Node = await _start("Normal", "Krieger"); w._ai.set_process(false); w._player.rotation.y = 0.0; _kopf = w._player.get_node("Head")
		if OS.get_environment("SICHT") == "aussen": w._player._set_third_person(true)
		var n: Sounds = Sounds._get_node()
		AudioServer.add_bus_effect(0, _band)  # hinten angehängt, also hinter dem Begrenzer
		if "ruhe" in teile: await _sec(3.0); print("* ", (await _aufnehmen("Stehen, mit Musik", 15.0))[1])
		if "musik" in teile: await _musik(n)
		n._music.stop(); n._pause.stop(); await _sec(0.5)
		if "ruhe" in teile: print("* ", (await _aufnehmen("Stehen, Musikpause", 5.0))[1])
		if "umgebung" in teile: await _umgebung(w, n)
		if "einzeln" in teile: await _einzeln()
		if "gedraenge" in teile:
			if OS.get_environment("KARTE") != "": _karte(w, OS.get_environment("KARTE"))
			await _gedraenge()
		if "dorf" in teile: await _dorf(w)
		get_tree().quit(0)
