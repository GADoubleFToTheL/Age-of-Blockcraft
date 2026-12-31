class_name FigureView
extends TextureRect
## Eine Figur auf ihrer eigenen kleinen Bühne, von vorn, z. B. eine Klasse im Startbildschirm. Wie groß, sagt custom_minimum_size.
## Gezeichnet wird sie nur, solange man sie sieht, und so fein wie der Bildschirm. Ohne "stage" bewegt sie sich, wie wenn sie im Dorf steht.
## Mit "stage" (data/classes.json) hat sie eine eigene Haltung und farbiges Licht von hinten; dann lebt sie nur, solange live(true) gilt, sonst
## ist sie ein stehendes Bild: Eine Reihe von Bühnen in jedem Bild neu zu zeichnen kostete zu viel.

const ALOFT: float = 1000.0  ## so hoch schwebt die Bühne: Das Licht der Figuren fragt auch hier, wie tief sie in der Welt des Spiels unter der Erde stehen
const FAR_BACK: float = 3.6  ## so viele Blöcke steht die Kamera vor einer Figur mit "stage" …
const EYE: float = 0.8  ## … und so hoch: Von etwas unter der Brust gesehen wirkt sie groß
const CHARM: float = 0.62  ## so groß ist das Bild ihrer Fähigkeit über der Hand
const PICTURE := Vector2(268, 242)  ## Punkte: Bilder der Bühne (tools/malen/werkbank.py), breiter als eine Kachel …
const BLOCK: float = 88.0  ## … und so breit ist darauf ein Block: Mit "right" rückt die Baumscheibe mit unter die Füße
const BREATH: Dictionary[String, Vector3] = {  ## so weit bewegen sich ihre Teile beim Atmen hin und her, in Grad
	"torso": Vector3(1.2, 0.0, 0.0), "head": Vector3(0.0, 3.0, 0.0), "arm-left": Vector3(2.5, 0.0, 0.0), "arm-right": Vector3(2.5, 0.0, 0.0)}

var figure: Figure  ## null, wenn es das Modell nicht gibt; hold("…") gibt ihr etwas anderes in die Hand
var _stage := SubViewport.new()
var _pose: Dictionary[Node3D, Vector3] = {}  ## Teile der Figur und ihre Drehung in Grad
var _layers: Array[TextureRect] = []  ## Bretterwand und Schein
var _live: bool = true
var _time: float = 0.0


## model, weapon, entry: wie in data/classes.json; cloth: Farbe des Volks.
func _init(model: String, weapon: String, cloth: Color, entry: Dictionary = {}) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	var floating := Node3D.new()
	floating.position.y = ALOFT
	_stage.add_child(floating)
	figure = Figure.create(model, Player.BODY_HEIGHT, cloth)
	if figure != null:
		figure.rotation_degrees.y = 20.0
		floating.add_child(figure)
		figure.hold(weapon, not entry.has("stage") or bool(entry["stage"].get("aims", false)))
		figure.play(Figure.animation_for(false, false, false, figure.is_armed()))
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 1.23, -3.3)  # Platz für Hut und Helmbusch
	camera.rotation_degrees = Vector3(-3.0, 180.0, 0.0)  # die Figur schaut nach -Z
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.5
	floating.add_child(camera)
	_add_light(Vector3(-35.0, 150.0, 0.0), Color.WHITE, 1.0)
	add_child(_stage)
	texture = _stage.get_texture()
	if figure != null and entry.has("stage"):
		_set_stage(entry, camera)


func _add_light(degrees: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	_stage.add_child(light)


## Aus _init: Haltung, Licht und was die Klasse kann.
func _set_stage(entry: Dictionary, camera: Camera3D) -> void:
	var stage: Dictionary = entry["stage"]
	figure.rotation_degrees.y = float(stage.get("turn", 20.0))
	figure.position.x = -float(stage.get("right", 0.0))
	figure.process_mode = Node.PROCESS_MODE_DISABLED  # sie bewegt sich nicht wie im Dorf, siehe _process
	for part: String in stage.get("pose", {}):
		var degrees: Array = stage["pose"][part]
		_pose[figure.find_child(part, true, false) as Node3D] = Vector3(degrees[0], degrees[1], degrees[2])
	_process(0.0)
	if stage.has("shows"):
		_show_ability(stage["shows"], Color.html(String(entry["tree"][stage["shows"]]["ability"]["color"])))
	if stage.has("nocks"):
		_nock(stage["nocks"])
	for layer: String in ["stage", "stage_light"]:  # Bretterwand und Baumscheibe, darüber der farbige Schein
		var picture: TextureRect = WindowFrame.image(load("res://assets/ui/%s.png" % layer), 0.0)
		picture.show_behind_parent = true
		add_child(picture)
		_layers.append(picture)
		if layer == "stage_light":
			picture.modulate = Color.html(String(stage["light"]))
			picture.material = CanvasItemMaterial.new()
			(picture.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	camera.position = Vector3(0.0, EYE, -FAR_BACK)
	camera.fov = 41.8
	camera.rotation_degrees.x = 3.4
	camera.environment.ambient_light_color = Color("#a9b4e0")
	_add_light(Vector3(-20.0, 330.0, 0.0), Color.html(String(stage["light"])), 2.0)
	_add_lamp(Color("#dcecff"), 1.0, 0.7, Vector3(0.0, 0.0, -0.4))  # die Faust ist unten dunkel gemalt, von vorn sähe sie sonst aus wie die eines anderen
	material = CanvasItemMaterial.new()  # Leuchtendes und Kanten sind schon mit ihrer Deckung verrechnet, sonst bekämen sie einen dunklen Saum
	(material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	clip_contents = true


## Was die Klasse kann (id aus ihrem Klassenbaum), schwebt als Bild über der rechten Hand und leuchtet die Figur an.
func _show_ability(id: String, color: Color) -> void:
	var charm := Sprite3D.new()
	charm.texture = load("res://assets/ui/stage_%s.png" % id)
	charm.pixel_size = CHARM / charm.texture.get_width()
	charm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_put_at_fist(charm, Vector3(0.0, 0.41, 0.0))
	_add_lamp(color, 1.5, 1.8, Vector3(0.0, 0.35, -0.3))  # etwas vor dem Bild: So liegt auch auf der Faust und im Gesicht Licht


func _add_lamp(color: Color, energy: float, reach: float, away: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	_put_at_fist(lamp, away)


## away: so viele Blöcke neben der rechten Faust, wie der Betrachter es sieht, -z auf ihn zu.
func _put_at_fist(node: Node3D, away: Vector3) -> void:
	var arm: Node3D = figure.find_child("arm-right", true, false)
	var seen := Transform3D()  # der Arm auf der Bühne; global_transform gilt noch nicht
	var part: Node = arm
	while part != _stage:
		seen = (part as Node3D).transform * seen
		part = part.get_parent()
	arm.add_child(node)
	node.position = seen.affine_inverse() * (seen * Figure.FIST + away)


## Ein Pfeil in der linken Hand, die Spitze nach vorn: Damit spannt sie den Bogen in der rechten.
func _nock(model: String) -> void:
	var arrow: Node3D = Models.weapon(model)
	figure.find_child("arm-left", true, false).add_child(arrow)
	arrow.scale = Vector3.ONE * Figure.WEAPON_SCALE
	arrow.rotation_degrees.x = 180.0
	arrow.position = Figure.FIST * Vector3(-1.0, 1.0, 1.0) + Vector3(0.0, -0.5, 0.0)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	visibility_changed.connect(_rest)
	_fit()


func _fit() -> void:
	if not is_inside_tree():  # die Seite ist gerade weg, das Fenster meldet ihr noch eine neue Größe
		return
	_stage.size = (size * get_viewport().get_stretch_transform().get_scale()).max(Vector2(2.0, 2.0))
	for layer: TextureRect in _layers:
		layer.size = PICTURE * size.y / PICTURE.y
		layer.position.x = (size.x - layer.size.x) / 2.0 - figure.position.x * BLOCK * size.y / PICTURE.y
	_rest()


## Mit "stage": true = sie atmet, false = sie steht still.
func live(on: bool) -> void:
	_live = on
	_rest()


## Unsichtbar steht auch die Bewegung still; das Zeichnen lässt Godot dann von selbst (UPDATE_WHEN_VISIBLE).
func _rest() -> void:
	var moves: bool = _live and is_visible_in_tree()
	_stage.process_mode = Node.PROCESS_MODE_INHERIT if moves else Node.PROCESS_MODE_DISABLED
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if _live else SubViewport.UPDATE_ONCE
	set_process(moves and not _pose.is_empty())


func _process(delta: float) -> void:
	_time += delta
	for part: Node3D in _pose:
		part.rotation_degrees = _pose[part] + BREATH.get(String(part.name), Vector3.ZERO) * sin(_time * 2.0)
