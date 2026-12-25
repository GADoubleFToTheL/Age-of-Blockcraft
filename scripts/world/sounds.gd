class_name Sounds
extends Node
## Spielt alle Töne und die Musik. Welcher Ton aus welchen Dateien besteht und wie laut er ist, steht in data/sounds.json:
## "files" (aus assets/sounds/; bei mehreren wird jedes Mal eine zufällige genommen), "volume" (Dezibel, 0 = wie aufgenommen),
## "pitch" (zufällige Tonhöhe, 1 = immer gleich), "range" (so viele Blöcke weit zu hören), "gap" (Sekunden Mindestabstand
## zum selben Ton), "voices" (nur spielen, solange weniger Töne laufen – so übertönt viel Hämmern nichts Wichtiges),
## "stops_music" (Musik schweigt danach eine Pause lang).
## "loop" (leise Dauerschleife der Umgebung: Sie läuft über surround, nicht über at oder ui).
## Musik steht in data/settings.json bei "sound": ruhige Stücke ("music_tracks") und die für den Kampf ("battle"), je mit einer festen
## Lautstärke in Dezibel. Nur sie gleicht laute und leise Stücke an, zusammengedrückt wird nichts.
## In der Karte schwebt man hoch über dem Dorf: Dort reicht jeder Ton weiter, dafür sind weniger Arbeitsschläge (Töne mit "voices") zugleich zu
## hören. Beides steht in data/settings.json bei "sound": "map_range" und "map_voices".
## Wer einen Ton selbst bestimmt, nennt ihn in seinen Daten: "sound" (Schuss, Fähigkeit, Material, Ofen), "lands" (Geschoss bleibt stecken),
## "draw" (Bogen spannen), "strike" (Schlag einer Einheit, sonst eine Klinge).
## Der Rest des Spiels nennt nur den Namen: Sounds.at(name, ort) in der Welt, Sounds.ui(name) ohne Ort.
## Kein Autoload: der Knoten entsteht beim ersten Aufruf und bleibt beim Wechsel zwischen Startbildschirm und Welt.

const SOUND_DIR: String = "res://assets/sounds/"
const MUSIC_DIR: String = "res://assets/music/"
const BUSES: Dictionary = {"master": "Master", "effects": "Effects", "music": "Music"}  ## Regler -> Kanal in Godots Mischpult; alle laufen über Master
const MAP_EARS: StringName = &"map_ears"  ## in dieser Gruppe steckt der Hörort der Karte
const NEAR: float = 0.15  ## bis zu diesem Anteil der Reichweite ist ein Ton voll zu hören, danach wird er leiser

static var _node: Sounds

var _sounds: Dictionary
var _streams: Dictionary = {}  ## Name -> AudioStreamRandomizer
var _last: Dictionary = {}  ## [Name, Quelle] -> Zeitpunkt des letzten Abspielens (ms)
var _voices: int  ## höchstens so viele Töne gleichzeitig (die Musik und ihre Pausenuhr zählen mit)
var _map_voices: int  ## in der Karte: höchstens so viele, solange auch Arbeit dabei ist
var _map_range: float
var _music := AudioStreamPlayer.new()  ## ruhige Musik
var _battle := AudioStreamPlayer.new()  ## Kampfmusik; hängt unter _music, damit sie bei den Tönen nicht mitzählt
var _pause := Timer.new()  ## Stille zwischen zwei ruhigen Stücken
var _tracks: Dictionary = {}  ## je Spieler (_music, _battle) seine Stücke: Name -> Dezibel
var _waiting: Dictionary = {}  ## je Spieler die Stücke, die noch kommen
var _kept: Array = []  ## hält die Kampfstücke im Speicher: Beim ersten Treffer soll nichts von der Platte kommen
var _fight: Dictionary  ## "battle" aus den Einstellungen
var _battle_left: float = 0.0  ## Sekunden, bis die Kampfmusik endet
var _jingle: Node  ## Sieg oder Niederlage, solange die Melodie läuft
var _loops: Dictionary = {}  ## Schleifen der Umgebung: Name -> Spieler, auch sie hängen unter _music
var _around: String = ""  ## die Schleife, die gerade zu hören ist
var _around_fade: float  ## Sekunden, bis eine Schleife ganz da oder ganz weg ist


## Ton an einem Ort der Welt. source: wer ihn macht – "gap" gilt dann für jeden einzeln (sonst würde ein Dorfbewohner
## in der Ferne das eigene Hämmern verdrängen). Außer Hörweite passiert nichts.
static func at(id: String, position: Vector3, source: Object = null) -> bool:
	return not id.is_empty() and _get_node()._play(id, position, source)


## Ton ohne Ort: Knöpfe, Meldungen und was die Figur selbst macht.
static func ui(id: String) -> bool:
	return not id.is_empty() and _get_node()._play(id, null, _get_node())  # eigene Quelle: Einheiten verdrängen den eigenen Schlag oder Schuss nicht


## Beim Startbildschirm und beim Betreten der Welt; ein Kampf von vorhin ist damit vorbei.
static func start_music() -> void:
	var node: Sounds = _get_node()
	node._battle_left = 0.0
	if not node._music.playing and node._pause.is_stopped():
		node._next_track.call_deferred(node._music)


## Ein Treffer, der den Spieler angeht: Kampfmusik, bis "seconds" lang keiner mehr kam. Zwei Schwellen, sonst wechselt die Musik am Rand einer
## Schlacht hin und her: Anfangen muss es nahe am Hörer ("near"), weitergehen darf es auch weiter weg ("far").
static func battle(position: Vector3) -> void:
	var node: Sounds = _get_node()
	var ears: Node3D = node._ears()
	if ears != null and not is_instance_valid(node._jingle) \
			and ears.global_position.distance_to(position) < float(node._fight.get("far" if node._battle_left > 0.0 else "near", 0.0)):
		node._battle_left = float(node._fight.get("seconds", 30.0))


## Welche Schleife der Umgebung läuft ("" = keine). Beim Wechsel blendet sie weich über. louder: um so viele Dezibel lauter als in sounds.json.
static func surround(id: String, louder: float = 0.0) -> void:
	var node: Sounds = _get_node()
	node._around = id
	if node._loops.has(id):
		(node._loops[id] as Node).set_meta("volume", float(node._sounds[id].get("volume", 0.0)) + louder)


## Name des Tons für einen Block: kind = "hit", "break", "place" oder "step"; das Material nennt blocks.json als "sound".
static func of_block(kind: String, block: Dictionary) -> String:
	return "" if block.is_empty() else "%s_%s" % [kind, String(block.get("sound", "stone"))]


## Lautstärke 0 … 1 eines Reglers (BUSES).
static func volume(kind: String) -> float:
	_get_node()
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(BUSES[kind]))


static func set_volume(kind: String, value: float) -> void:
	_get_node()
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(BUSES[kind]), clampf(value, 0.0, 1.0))


## Alle Regler; settings: "sound" aus GameData.load_game.
static func load_volumes(settings: Dictionary) -> void:
	for kind: String in BUSES:
		set_volume(kind, float(settings.get(kind, 1.0)))


static func _get_node() -> Sounds:
	if not is_instance_valid(_node):
		_node = Sounds.new()
		_node._setup()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)  # beim Start ist die Wurzel noch beschäftigt
	return _node


func _setup() -> void:
	name = "Sounds"
	process_mode = Node.PROCESS_MODE_ALWAYS  # Knöpfe und Musik auch im Esc-Menü
	_sounds = GameData.load_json(GameData.SOUNDS_PATH)
	var settings: Dictionary = GameData.load_game(GameData.SETTINGS_PATH).get("sound", {})
	_voices = int(settings.get("voices", 32))
	_map_voices = int(settings.get("map_voices", 6))
	_map_range = float(settings.get("map_range", 2.5))
	for kind: String in BUSES:
		if AudioServer.get_bus_index(BUSES[kind]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, BUSES[kind])
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()  # viele Töne zugleich: begrenzen statt kratzen
		limiter.ceiling_db = -1.5  # zwischen zwei Messpunkten schwingt der Ton noch etwas höher, so bleibt er unter -1
		AudioServer.add_bus_effect(0, limiter)
	_node = self  # load_volumes braucht ihn schon
	load_volumes(settings)
	_fight = settings.get("battle", {})
	_tracks = {_music: settings.get("music_tracks", {}), _battle: _fight.get("tracks", {})}
	for track: String in _tracks[_battle]:
		_kept.append(load(MUSIC_DIR + track + ".ogg"))
	_music.bus = BUSES["music"]
	_battle.bus = BUSES["music"]
	_music.add_child(_battle)
	add_child(_music)
	_around_fade = float(settings.get("ambience", {}).get("fade", 3.0))
	for id: String in _sounds:
		if _sounds[id].get("loop", false):
			_loops[id] = _loop(_sounds[id])
	_pause.one_shot = true
	_pause.wait_time = maxf(float(settings.get("music_pause", 30.0)), 0.1)
	_pause.timeout.connect(_next_track.bind(_music))
	add_child(_pause)
	_music.finished.connect(_pause.start)


## Jeder Knopf im Spiel klickt, ohne dass die Fenster etwas davon wissen müssen.
func _enter_tree() -> void:
	get_tree().node_added.connect(_add_click)
	for button: Node in get_tree().root.find_children("*", "BaseButton", true, false):
		_add_click(button)


func _add_click(node: Node) -> void:
	var button := node as BaseButton
	if button != null and not button.pressed.is_connected(_click):
		button.pressed.connect(_click)


func _click() -> void:
	_play("click", null, self)


## Nächstes Stück: Alle kommen dran, bevor sich eins wiederholt, und nie läuft dasselbe zweimal hintereinander.
func _next_track(player: AudioStreamPlayer) -> void:
	_pause.stop()
	var waiting: Array = _waiting.get_or_add(player, [])
	if waiting.is_empty():
		waiting.append_array(_tracks[player].keys())
		waiting.shuffle()
		if not waiting.is_empty() and waiting.back() == player.get_meta("track", ""):
			waiting.reverse()
	if waiting.is_empty():
		return
	var track: String = waiting.pop_back()
	player.set_meta("track", track)
	player.set_meta("volume", float(_tracks[player][track]))
	player.stream = load(MUSIC_DIR + track + ".ogg") as AudioStream
	player.play()
	_fade(player, true, 0.0)  # gleich mit der Lautstärke dieses Stücks


func _process(delta: float) -> void:
	if _battle_left > 0.0:
		if not _battle.playing:
			_next_track(_battle)
		if not get_tree().paused:  # im Esc-Menü steht auch der Kampf still
			_battle_left -= delta
			if _battle_left <= 0.0 and not _music.playing:
				_next_track(_music)
	var step: float = delta / float(_fight.get("fade", 2.0))
	_fade(_music, _battle_left <= 0.0, step)
	_fade(_battle, _battle_left > 0.0, step)
	if get_tree().paused:
		return  # die Welt schweigt im Esc-Menü
	for id: String in _loops:
		var player: AudioStreamPlayer = _loops[id]
		if id == _around and not player.playing:
			player.play(randf() * player.stream.get_length())  # nicht immer mit demselben Vogel
		_fade(player, id == _around, delta / _around_fade)


func _loop(data: Dictionary) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path_of(data["files"][0])) as AudioStream
	(player.stream as AudioStreamOggVorbis).loop = true
	player.bus = BUSES["effects"]
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.set_meta("volume", float(data.get("volume", 0.0)))
	_music.add_child(player)
	return player


## Blendet weich ein oder aus; ganz ausgeblendet hält der Spieler an. Sinus über dem Anteil: Kreuzen sich zwei, bleibt es in der Mitte gleich laut.
func _fade(player: AudioStreamPlayer, on: bool, step: float) -> void:
	var share: float = move_toward(player.get_meta("share", 0.0), float(on), step)
	player.set_meta("share", share)
	var volume: float = sin(share * PI / 2.0) * db_to_linear(player.get_meta("volume", 0.0))
	if not is_equal_approx(player.volume_linear, volume):  # jedes Setzen tauscht im Ton-Thread die Angaben aus, dabei ist er einmal abgestürzt
		player.volume_linear = volume
	if share == 0.0 and not on and player.playing:
		player.stop()


## Wo man hört: Kopf der Figur oder Hörort der Karte.
func _ears() -> Node3D:
	if not is_inside_tree():
		return null
	var ears: Node3D = get_viewport().get_audio_listener_3d()
	return get_viewport().get_camera_3d() if ears == null else ears


## place: Vector3 oder null (ohne Ort).
func _play(id: String, place: Variant, source: Object) -> bool:
	var data: Dictionary = _sounds.get(id, {})
	if data.is_empty():
		push_warning("Ton '%s' fehlt in data/sounds.json" % id)
		return false
	if not is_inside_tree():
		return false  # allererstes Bild: der Knoten hängt noch nicht im Spiel
	var reach: float = float(data.get("range", 40.0))
	if place != null:
		var ears: Node3D = _ears()
		if ears == null:
			return false
		var voices: int = mini(_voices, int(data.get("voices", _voices)))
		if ears.is_in_group(MAP_EARS):
			reach *= _map_range
			voices = mini(voices, _map_voices) if data.has("voices") else voices
		if ears.global_position.distance_to(place) > reach or get_child_count() >= voices:
			return false
	if not _is_due(id, source, float(data.get("gap", 0.05)), Time.get_ticks_msec()):
		return false
	var player: Node = AudioStreamPlayer.new() if place == null else AudioStreamPlayer3D.new()
	player.set("stream", _stream(id, data))
	player.set("volume_db", float(data.get("volume", 0.0)))
	player.set("bus", BUSES["effects"])
	if place != null:
		player.set("max_distance", reach)
		player.set("unit_size", reach * NEAR)
		player.set("max_db", float(data.get("volume", 0.0)))  # sonst wird alles Nahe gleich laut
		player.set("attenuation_filter_cutoff_hz", 20500.0)  # Filter aus: Godot nimmt sonst jedem Ton in der Welt die Höhen, auch ganz nah
		player.process_mode = Node.PROCESS_MODE_PAUSABLE  # die Welt schweigt im Esc-Menü
	add_child(player)
	if place != null:
		(player as Node3D).global_position = place
	player.connect("finished", player.queue_free)
	player.call("play")
	if bool(data.get("stops_music", false)):
		_jingle = player
		_battle_left = 0.0
		_battle.stop()
		_music.stop()
		_pause.start()
	return true


## Darf dieser Ton schon wieder? Merkt sich den Zeitpunkt, wenn ja.
func _is_due(id: String, source: Object, gap: float, now: int) -> bool:
	var key: Array = [id, 0 if source == null else source.get_instance_id()]
	if _last.has(key) and now - int(_last[key]) < gap * 1000.0:
		return false
	if _last.size() > 500:
		_last.clear()  # Einträge von Einheiten, die es längst nicht mehr gibt
	_last[key] = now
	return true


func _stream(id: String, data: Dictionary) -> AudioStreamRandomizer:
	if not _streams.has(id):
		var stream := AudioStreamRandomizer.new()
		stream.random_pitch = float(data.get("pitch", 1.0))
		for file: String in data.get("files", []):
			stream.add_stream(-1, load(path_of(file)) as AudioStream)
		_streams[id] = stream
	return _streams[id]


## Kurze Töne liegen als WAV vor: Eine OGG-Datei zu starten kostet jedes Mal 0,7 ms (gemessen), das ist in einer Schlacht zu viel.
## OGG nur für lange Töne, die selten kommen (Sieg, Niederlage).
static func path_of(file: String) -> String:
	var path: String = SOUND_DIR + file
	return path + (".wav" if ResourceLoader.exists(path + ".wav") else ".ogg")
