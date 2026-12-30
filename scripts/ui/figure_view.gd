class_name FigureView
extends TextureRect
## Eine Figur auf ihrer eigenen kleinen Bühne, von vorn und in Bewegung, z. B. eine Klasse im Startbildschirm. Wie groß, sagt
## custom_minimum_size. Gezeichnet wird sie nur, solange man sie sieht, und so fein wie der Bildschirm.

var figure: Figure  ## null, wenn es das Modell nicht gibt; hold("…") gibt ihr etwas anderes in die Hand
var _stage := SubViewport.new()


## model, weapon: wie in data/classes.json; cloth: Farbe des Volks.
func _init(model: String, weapon: String, cloth: Color) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	figure = Figure.create(model, Player.BODY_HEIGHT, cloth)
	if figure != null:
		figure.rotation_degrees.y = 20.0
		_stage.add_child(figure)
		figure.hold(weapon, true)
		figure.play(Figure.animation_for(false, false, false, figure.is_armed()))
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 1.23, -3.3)  # Platz für Hut und Helmbusch
	camera.rotation_degrees = Vector3(-3.0, 180.0, 0.0)  # die Figur schaut nach -Z
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.5
	_stage.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 150.0, 0.0)
	_stage.add_child(light)
	add_child(_stage)
	texture = _stage.get_texture()


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	visibility_changed.connect(_rest)
	_fit()
	_rest()


func _fit() -> void:
	_stage.size = (size * get_viewport().get_stretch_transform().get_scale()).max(Vector2(2.0, 2.0))


## Unsichtbar steht auch die Bewegung still; das Zeichnen lässt Godot dann von selbst (UPDATE_WHEN_VISIBLE).
func _rest() -> void:
	_stage.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
