class_name Figure
extends Node3D
## Sichtbare Gestalt einer Einheit oder der Spielfigur: ein Modell aus assets/units/ mit seinen Bewegungen.
## Welches Modell, steht als "model" in data/units.json bzw. data/player.json.

const MODEL_DIR: String = "res://assets/units/"
const MODEL_HEIGHT: float = 2.7  ## so hoch ist jedes Modell von der Sohle bis zum Scheitel; Hut, Helm oder Krone ragen darüber hinaus
const SHADER: Shader = preload("res://assets/units/figure.gdshader")

const HAND := Vector3(-0.2, -1.2, 0.0)  ## Hand am rechten Arm des Modells (dessen Maße), Arm hängt nach -Y
const FIST := Vector3(-0.2, -0.9, 0.0)  ## Werkzeug und Schwert sind dünn: ihr Stiel steckt in der Faust
const WEAPON_SCALE: float = 2.2  ## die Waffenmodelle sind klein gebaut
const LOD_BIAS: float = 0.25  ## ab gut 10 Blöcken halb so viele Dreiecke; von selbst nähme Godot die einfachen Fassungen erst ab 50

static var _skins: Dictionary[String, ShaderMaterial] = {}  ## Modell und Volksfarbe -> Oberfläche; gleiche Figuren teilen sie sich

var _animations: AnimationPlayer
var _weapon: Node3D  ## Waffe oder Werkzeug in der rechten Hand, null = leer
var _weapon_key: String = ""
var _muzzle: Vector3  ## Mündung der Schusswaffe in ihren Maßen
var _aims: bool = false  ## die Hand hält eine Schusswaffe
var _fade: Tween  ## lässt den Schein (glow) wieder verschwinden


## Modell laden und auf "height" Blöcke Höhe bringen (bis zum Scheitel). cloth: Volksfarbe, sie färbt nur Kleidung und Armbinden.
## Gibt null zurück, wenn kein Modell genannt ist oder die Datei fehlt – dann bleibt die schlichte Form.
static func create(model: String, height: float, cloth: Color) -> Figure:
	var scene: Node3D = Models.open(MODEL_DIR + model + ".glb")
	if scene == null:
		return null
	scene.scale = Vector3.ONE * height / MODEL_HEIGHT
	scene.rotation.y = PI  # die Modelle schauen nach +Z, Einheiten laufen nach -Z
	var figure := Figure.new()
	figure.add_child(scene)
	figure._animations = scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if figure._animations != null:
		figure._animations.mixer_applied.connect(figure._keep_aim)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _skin(model, mesh, cloth)
		mesh.lod_bias = LOD_BIAS
	return figure


static func _skin(model: String, mesh: MeshInstance3D, cloth: Color) -> ShaderMaterial:
	var key: String = model + cloth.to_html()
	if not _skins.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = SHADER
		skin.set_shader_parameter("picture", (mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		skin.set_shader_parameter("cloth", cloth)
		_skins[key] = skin
	return _skins[key]


## Welche Bewegung zu sehen ist. Laufen geht vor, damit niemand im Stehen über den Boden rutscht.
static func animation_for(moving: bool, working: bool, attacking: bool, armed: bool = false) -> String:
	if moving:
		return "walk"
	if attacking:
		return "holding-right-shoot" if armed else "attack-melee-right"
	if working:
		return "interact-right"
	return "holding-right" if armed else "idle"  # die Schusswaffe bleibt im Anschlag


## Waffe oder Werkzeug in die rechte Hand geben (Modell aus assets/weapons/, color für Klinge oder Kopf); "" = Hand leer.
## gun: Schusswaffe – sie bleibt im Anschlag, alles andere wird geschwungen.
func hold(model: String, color: Color = Color.TRANSPARENT, gun: bool = false) -> void:
	var key: String = model + color.to_html()
	if key == _weapon_key:
		return
	_weapon_key = key
	if _weapon != null:
		_weapon.queue_free()
	_weapon = Models.weapon(model, color)
	_aims = gun and _weapon != null
	var arm: Node3D = find_child("arm-right", true, false) as Node3D
	if _weapon == null or arm == null:
		return
	arm.add_child(_weapon)
	for mesh: MeshInstance3D in _weapon.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = LOD_BIAS
	if _aims:
		_muzzle = Models.muzzle_of(_weapon)
	# Der Lauf (-Z) zeigt in Richtung des Arms (-Y), die Oberseite nach vorn – bei gehobenem Arm also nach oben.
	_weapon.transform = Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) * WEAPON_SCALE, HAND if _aims else FIST)


## Beim Laufen schwingt der Arm mit – mit Schusswaffe bleibt er oben, sonst ginge das Mündungsfeuer in den Boden.
func _keep_aim() -> void:
	if _aims and _animations.assigned_animation == "walk":
		(_weapon.get_parent() as Node3D).rotation = Vector3(-PI / 2.0, 0.0, 0.0)


func is_armed() -> bool:
	return _aims


## Zeigt oder versteckt die Waffe in der Hand (ein geworfener Speer ist kurz weg).
func show_weapon(on: bool) -> void:
	if _weapon != null:
		_weapon.visible = on


## Mündungsfeuer an der Schusswaffe in der Hand; size aus "flash".
func flash(size: float) -> void:
	if _aims:
		MuzzleFlash.fire(_weapon, _muzzle, size)


## Farbiger Schein über der ganzen Gestalt, z. B. grün bei Heilung oder blau, solange sie friert.
func glow(color: Color, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color, 0.55)
	_cover(material)
	_fade = create_tween()
	_fade.tween_interval(maxf(0.0, seconds - 0.5))
	_fade.tween_property(material, "albedo_color:a", 0.0, minf(seconds, 0.5))
	_fade.tween_callback(_cover.bind(null))


func _cover(material: Material) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = material


## Bewegung zeigen. Eine zu Ende gelaufene Bewegung beginnt beim nächsten Aufruf von vorn.
func play(animation: String) -> void:
	if _animations != null and _animations.current_animation != animation and _animations.has_animation(animation):
		_animations.play(animation, 0.15)
