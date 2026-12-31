class_name Figure
extends Node3D
## Sichtbare Gestalt einer Einheit oder der Spielfigur: ein Modell aus assets/units/ mit seinen Bewegungen.
## Welches Modell, steht als "model" in data/units.json bzw. data/player.json.

const MODEL_DIR: String = "res://assets/units/"
const PART_DIR: String = MODEL_DIR + "nations/"  ## woran man ein fremdes Volk am Umriss erkennt: Eberfell, Schwingen, Haube (ai.json, "people")
const FOE_DIR: String = MODEL_DIR + "foes/"  ## dieselben Köpfe noch einmal mit grimmigem Gesicht und Kriegsbemalung: Wer das Zeichen eines fremden Volks trägt, bekommt ihn
const ARM_DIR: String = MODEL_DIR + "arms/"  ## derselbe rechte Arm noch einmal, nur für die Ich-Sicht: viel dichter gemalt, die Finger einzeln
const MODEL_HEIGHT: float = 2.7  ## so hoch ist jedes Modell von der Sohle bis zum Scheitel; Hut, Helm oder Krone ragen darüber hinaus
const SHADER: Shader = preload("res://assets/units/figure.gdshader")
const GLOW: Shader = preload("res://assets/units/glow.gdshader")
const SHADE: Texture2D = preload("res://assets/effects/shade.tres")  ## runder Fleck unter den Füßen …
const SHADE_SIZE := Vector3(1.1, 0.7, 1.1)  ## … so groß, am Rand ganz weich. Er reicht kaum unter die Füße: Wer springt, hat keinen …
const SHADE_DARK: float = 0.45  ## … und in der Mitte so dunkel
const GROUND_LAYER: int = 4  ## Ebene des Geländes (scenes/world.tscn): Nur dort ist er zu sehen, nicht auf Schuhen und Häusern

const HAND := Vector3(-0.2, -1.2, 0.0)  ## Hand am rechten Arm des Modells (dessen Maße), Arm hängt nach -Y
const FIST := Vector3(-0.2, -0.9, 0.0)  ## Werkzeug und Schwert sind dünn: ihr Stiel steckt in der Faust
const WEAPON_SCALE: float = 2.2  ## die Waffenmodelle sind klein gebaut
const LOD_BIAS: float = 0.25  ## ab gut 10 Blöcken halb so viele Dreiecke; von selbst nähme Godot die einfachen Fassungen erst ab 50
const STEP: float = 1.0 / 30.0  ## Sekunden: Ein großes Dorf kostet zu viel, wenn sich jede Figur in jedem Bild bewegt (siehe pauses)
const FAR: float = 20.0  ## je so viele Blöcke von der Kamera weg ein Schritt Pause mehr
const MOST_PAUSES: int = 4

const DEEP_FALL: float = 5.5  ## Blöcke je Sekunde: Erst so schnell ist es ein Fall. Eine Stufe hinunter bringt 4,4, sonst zuckte jeder auf jeder Treppe.
const POSES: Dictionary[String, Dictionary] = {  ## Haltungen, für die Modelle keine Bewegung mitbringen: Drehung der Teile in Grad, "root" = Platz der Hüfte
	"jump": {"leg-left": Vector3(22, 0, 0), "leg-right": Vector3(-38, 0, 0), "torso": Vector3(6, 0, 0),
		"arm-left": Vector3(-62, 0, 14), "arm-right": Vector3(28, 0, -14), "head": Vector3(-8, 0, 0)},
	"fall": {"leg-left": Vector3(-14, 0, 8), "leg-right": Vector3(12, 0, -8), "torso": Vector3(10, 0, 0),
		"arm-left": Vector3(-20, 0, 52), "arm-right": Vector3(-20, 0, -52), "head": Vector3(12, 0, 0)},
	"guard": {"root": Vector3(0, -0.06, 0.05), "leg-left": Vector3(-24, 0, 0), "leg-right": Vector3(22, 0, 0), "torso": Vector3(9, -14, 0),
		"arm-left": Vector3(-52, 0, 8), "arm-right": Vector3(-86, 0, 12), "head": Vector3(-6, 14, 0)},  # kampfbereit: Waffe oben, ein Bein vor
	"slump": {"root": Vector3(0, -0.8, 0), "leg-left": Vector3(-88, 12, 0), "leg-right": Vector3(-88, -12, 0), "torso": Vector3(14, 0, 0),
		"arm-left": Vector3(-52, 0, 10), "arm-right": Vector3(-46, 0, -12), "head": Vector3(38, 0, 6)}}

const FLASH: float = 0.1  ## so viele Sekunden blitzt ein Getroffener hell auf …
const FLASH_PAUSE: float = 0.35  ## … und frühestens so lange nach dem letzten Mal wieder: Schneller als dreimal in der Sekunde blitzt nichts
const FLINCH: float = 0.18  ## so lange zuckt er vom Angreifer weg …
const FLINCH_DEGREES: float = 12.0  ## … und so weit
const STRIKE: String = "attack-melee-right"
const OVERHEAD: float = 0.25  ## bei dieser Sekunde von STRIKE saust die Klinge gerade von oben herunter, nach vier Bildern ist sie am Gegner
const FOLLOW: float = 0.17  ## … und so lange schwingt der Arm danach noch aus
const SWING: float = 0.3  ## im Gehen und beim Zaubern: So lange kommt der Arm von oben herunter, während die Beine weitermachen
const TRAIL: float = deg_to_rad(75.0)  ## so weit zieht die Klinge dabei einen hellen Bogen nach

static var white: StandardMaterial3D = _flare()  ## liegt beim Aufblitzen über der Gestalt, eins für alle
static var _skins: Dictionary[String, ShaderMaterial] = {}  ## Bild und Volksfarbe -> Oberfläche; gleiche Figuren teilen sie sich, auch alle Teile eines Volks

var _model: String
var _animations: AnimationPlayer
var _shown: String = ""  ## diese Bewegung ist zu sehen
var _due: float = randf() * STEP  ## Sekunden, um die ihre Bewegung noch weiterrücken muss (gestreut: sonst rücken alle im selben Bild)
var _pause: float = 0.0  ## … und ab wie vielen das geschieht
var _weapon: Node3D  ## Waffe oder Werkzeug in der rechten Hand, null = leer
var _weapon_model: String = ""
var _muzzle: Vector3  ## Mündung der Schusswaffe in ihren Maßen
var _aims: bool = false  ## die Hand hält eine Schusswaffe
var _fade: Tween  ## lässt den Schein (glow) wieder verschwinden
var _glow: ShaderMaterial  ## der Schein einer Fähigkeit, null = keiner
var _shade := Decal.new()  ## dunkelt den Boden auch dort ab, wo keine Sonne hinkommt: Sonst wirkt die Gestalt aufgeklebt
var _rest: Transform3D  ## so steht das Modell, wenn es nicht zuckt
var _away: Vector3  ## um diese Achse kippt es vom Angreifer weg
var _since_swing: float = INF  ## Sekunden seit dem letzten Hieb im Gehen
var _since_hit: float = INF  ## … seit dem letzten Treffer
var _since_flash: float = INF  ## … und seit dem Beginn des letzten Aufblitzens


## Modell laden und auf "height" Blöcke Höhe bringen (bis zum Scheitel). cloth: Volksfarbe, sie färbt nur Kleidung und Armbinden.
## part: was sie als Zeichen ihres Volks trägt (Datei aus PART_DIR), "" = nichts.
## Gibt null zurück, wenn kein Modell genannt ist oder die Datei fehlt – dann bleibt die schlichte Form.
static func create(model: String, height: float, cloth: Color, part: String = "") -> Figure:
	var scene: Node3D = Models.open(MODEL_DIR + model + ".glb")
	if scene == null:
		return null
	if part != "":
		_put_on(scene, model, part)
	scene.scale = Vector3.ONE * height / MODEL_HEIGHT
	scene.rotation.y = PI  # die Modelle schauen nach +Z, Einheiten laufen nach -Z
	scene.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # ihre Bewegungen laufen schon in jedem Bild
	var figure := Figure.new()
	figure._model = model
	figure.add_child(scene)
	figure._rest = scene.transform
	figure._shade.texture_albedo = SHADE
	figure._shade.size = SHADE_SIZE
	figure._shade.modulate.a = SHADE_DARK
	figure._shade.cull_mask = GROUND_LAYER
	figure._shade.distance_fade_enabled = true  # ab 40 Blöcken wäre er nur noch wenige Bildpunkte groß
	figure.add_child(figure._shade)
	figure._animations = scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if figure._animations != null:
		figure._animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # siehe _process
		figure._animations.mixer_applied.connect(figure._move_arm)
		_add_poses(figure._animations)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _skin(mesh, cloth)
		mesh.lod_bias = LOD_BIAS
	return figure


## Aus create: hängt das Teil an seine Gelenke. Jedes Netz darin heißt so wie der Körperteil, an dem es sitzt, und macht dann alles mit, was der macht
## (eine Haube dreht sich mit dem Kopf, der Umhang darunter nicht). Dazu das Gesicht eines Feindes: aus dem Ordner seines Volks, wenn es einen gibt
## (falcon_wings -> falcon/, dort ohne Kriegsbemalung), sonst das für alle.
static func _put_on(scene: Node3D, model: String, part: String) -> void:
	var foe: Node3D = Models.open(FOE_DIR + part.get_slice("_", 0) + "/" + model + ".glb")
	if foe == null:
		foe = Models.open(FOE_DIR + model + ".glb")
	if foe != null:
		(scene.find_child("head", true, false) as MeshInstance3D).mesh = (foe.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		foe.free()
	var piece: Node3D = Models.open(PART_DIR + part + ".glb")
	if piece == null:
		return
	for mesh: Node in piece.find_children("*", "MeshInstance3D", true, false):
		mesh.owner = null
		mesh.reparent(scene.find_child(mesh.name, true, false), false)
	piece.free()


## Aus create. Alle Figuren eines Modells teilen sich die Sammlung: Nur die erste legt sie an.
static func _add_poses(player: AnimationPlayer) -> void:
	var library: AnimationLibrary = player.get_animation_library("")
	for pose: String in POSES:
		if library.has_animation(pose):
			continue
		var animation := Animation.new()
		for part: String in POSES[pose]:
			var moves: bool = part == "root"
			var track: int = animation.add_track(Animation.TYPE_POSITION_3D if moves else Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, player.get_node(player.root_node).get_path_to(player.get_parent().find_child(part, true, false)))
			animation.track_insert_key(track, 0.0, POSES[pose][part] if moves else Quaternion.from_euler(POSES[pose][part] * PI / 180.0))
		library.add_animation(pose, animation)


## 1 = steigt, -1 = fällt, 0 = am Boden (oder nur eine Stufe hinunter). Wer gesprungen ist, bleibt bis zur Landung in der Luft.
func lift(on_floor: bool, speed_y: float) -> int:
	if on_floor or (speed_y <= 0.0 and speed_y > -DEEP_FALL and not _shown in ["jump", "fall"]):
		return 0
	return 1 if speed_y > 0.0 else -1


## Der rechte Arm noch einmal, für die Ich-Sicht: der eigens dafür gemalte aus ARM_DIR, sonst der des Modells. null, wenn es auch den nicht gibt.
func copy_hand() -> MeshInstance3D:
	var arm := find_child("arm-right", true, false) as MeshInstance3D
	if arm == null:
		return null
	var copy := MeshInstance3D.new()
	var skin := arm.material_override.duplicate() as ShaderMaterial
	copy.mesh = arm.mesh
	var own: Node3D = Models.open(ARM_DIR + _model + ".glb")
	if own != null:
		copy.mesh = (own.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		skin.set_shader_parameter("picture", (copy.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		own.free()
	skin.shader = Models.near(SHADER)
	copy.material_override = skin
	return copy


## Haltung des Arms, dessen Unterarm nach along zeigt. Maßstab wie an der Figur: Dort ist die Waffe WEAPON_SCALE-mal so groß.
static func arm_basis(along: Vector3, roll: float) -> Basis:
	var ahead: Vector3 = along.normalized()
	var side: Vector3 = Vector3.UP.cross(ahead).normalized()
	return (Basis(ahead, deg_to_rad(roll)) * Basis(side, -ahead, ahead.cross(side))).scaled(Vector3.ONE / WEAPON_SCALE)


static func _skin(mesh: MeshInstance3D, cloth: Color) -> ShaderMaterial:
	var picture: Texture2D = (mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	var key: String = picture.resource_path + cloth.to_html()
	if not _skins.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = SHADER
		skin.set_shader_parameter("picture", picture)
		skin.set_shader_parameter("cloth", cloth)
		_skins[key] = skin
	return _skins[key]


## Bewegung weiterrücken: groß im Bild in jedem Bild, sonst seltener.
func _process(delta: float) -> void:
	_react(delta)
	_since_swing += delta
	_due += delta
	if _due < _pause:
		return
	if _animations != null:
		_animations.advance(_due)
	_due = 0.0
	_pause = STEP * pauses(self, get_viewport().get_camera_3d(), _shown == "idle")


## Wie viele Schritte ihre Bewegung auslassen darf, ohne dass man es sieht: weit weg, außerhalb des Bildes oder wenn sie nur dasteht.
static func pauses(figure: Node3D, camera: Camera3D, idle: bool) -> int:
	if camera == null:
		return 0
	var middle: Vector3 = figure.global_position + Vector3.UP
	return mini(MOST_PAUSES, int(idle) + int(camera.global_position.distance_to(middle) / FAR)
		+ (0 if camera.is_position_in_frustum(middle) else 2))


## Welche Bewegung zu sehen ist. Laufen geht vor, damit niemand im Stehen über den Boden rutscht.
## strikes: der Hieb selbst, davor und danach steht er mit erhobener Waffe da.
static func animation_for(moving: bool, working: bool, attacking: bool, armed: bool = false, air: int = 0, strikes: bool = true) -> String:
	if air != 0:
		return "jump" if air > 0 else "fall"
	if moving:
		return "walk"
	if attacking:
		return "holding-right-shoot" if armed else STRIKE if strikes else "guard"
	if working:
		return "interact-right"
	return "holding-right" if armed else "idle"  # die Schusswaffe bleibt im Anschlag


## Waffe oder Werkzeug in die rechte Hand geben (Modell aus assets/weapons/); "" = Hand leer.
## gun: Schusswaffe – sie bleibt im Anschlag, alles andere wird geschwungen.
func hold(model: String, gun: bool = false) -> void:
	if model == _weapon_model:
		return
	_weapon_model = model
	if _weapon != null:
		_weapon.queue_free()
	_weapon = Models.weapon(model)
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


## Beim Laufen schwingt der rechte Arm mit, außer er hat zu tun: Eine Schusswaffe bleibt oben, sonst ginge das Mündungsfeuer in den Boden,
## und wer zuschlägt oder zaubert, holt von oben aus (swing). Arbeit und Kampf im Stehen haben ihre eigene Bewegung.
func _move_arm() -> void:
	var stands: bool = _animations.assigned_animation == "idle"
	if not stands and not _animations.assigned_animation in ["walk", "jump", "fall"]:
		return
	if _aims:
		if not stands:
			(_weapon.get_parent() as Node3D).rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	elif _since_swing < SWING:
		var arm := find_child("arm-right", true, false) as Node3D
		arm.rotation = Vector3(deg_to_rad(-150.0), 0.0, 0.0).lerp(arm.rotation, _since_swing / SWING)  # Winkel statt Quaternion: immer vorn herum


## Der rechte Arm schlägt einmal von oben, was auch immer die Beine gerade tun.
func swing() -> void:
	_since_swing = 0.0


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


## Ihr Schlag trifft genau jetzt: Der Arm kommt von oben herunter, und die Klinge zieht einen hellen Bogen nach.
func slash() -> void:
	if _animations != null and not _shown in ["walk", "jump", "fall"]:
		_shown = STRIKE
		_animations.play(STRIKE)
		_animations.seek(OVERHEAD, true)
	if _weapon == null:
		return
	var way: Array[Transform3D] = []
	for i: int in 9:  # der Arm dreht sich um die Schulter, und die ist der Nullpunkt seines Modells
		way.append(_weapon.transform.affine_inverse() * Transform3D(Basis(Vector3.LEFT, TRAIL * i / 8.0), Vector3.ZERO) * _weapon.transform)
	SwingArc.trail(_weapon, way)


## Getroffen: Sie zuckt von der Stelle from weg und hellt kurz auf, außer es blitzt gerade schon genug (bright = false, siehe Effects).
func strike(from: Vector3, bright: bool = true) -> void:
	var way: Vector3 = (global_position - from) * Vector3(1.0, 0.0, 1.0)
	_away = (Vector3.UP.cross(way) * global_basis).normalized()  # mal Basis von rechts: aus der Welt in die Maße der Figur
	_since_hit = 0.0
	if bright and _since_flash >= FLASH_PAUSE:
		_since_flash = 0.0
		_cover()


## Aufblitzen und Zucken laufen in jedem Bild, auch wenn ihre Bewegung Pause macht.
func _react(delta: float) -> void:
	if _since_hit < FLINCH:
		_since_hit += delta
		var left: float = maxf(0.0, 1.0 - _since_hit / FLINCH)
		(get_child(0) as Node3D).transform = _rest if left == 0.0 or _away == Vector3.ZERO \
			else Transform3D(Basis(_away, deg_to_rad(FLINCH_DEGREES) * left * left), Vector3.ZERO) * _rest
	var flashed: bool = _since_flash < FLASH
	_since_flash += delta
	if flashed and _since_flash >= FLASH:
		_cover()


## Besiegt: "die" = sie fällt auf den Rücken, "slump" = sie sinkt in sich zusammen. So bleibt sie.
func collapse(how: String) -> void:
	_shade.hide()  # wo die Füße standen, liegt niemand
	play(how)
	if _weapon != null:
		var falling: Tween = create_tween().set_parallel()
		var size: Vector3 = Models.bounds_of(_weapon).size
		if size.y > size.x:  # bliebe sie, wie sie in der Hand liegt, steckte sie senkrecht im Boden; nur die breite Armbrust liegt schon flach
			falling.tween_property(_weapon, "quaternion", Quaternion(Vector3.UP, -PI / 2.0) * _weapon.quaternion, 0.5)
		falling.tween_property(_weapon, "position:z", _weapon.position.z - 0.12, 0.5)
	_animations.speed_scale = 0.7
	_animations.animation_finished.connect(func(_name: StringName) -> void: set_process(false))


## Verblasst: 0 = ganz da, 1 = weg.
func fade(part: float) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.transparency = part
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Aufblitzen heißt: Die eigenen Farben werden heller, statt dass etwas darüber liegt. Gesicht und Rüstung bleiben zu erkennen.
static func _flare() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.albedo_color = Color(1.45, 1.38, 1.25)  # gut doppelt so viel Licht, etwas wärmer
	material.disable_fog = true  # sonst vervielfacht er in der Ferne mit der Farbe des Dunstes
	return material


## Der Schein einer Fähigkeit in dieser Farbe: Die Kanten leuchten, Gesicht, Rüstung und Volksfarbe bleiben zu erkennen.
static func shine(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("paint", Color(color, 0.95))
	return material


## Farbiger Schein an der ganzen Gestalt, z. B. grün bei Heilung oder blau, solange sie friert.
func glow(color: Color, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	_glow = shine(color)
	_cover()
	_fade = create_tween()
	_fade.tween_interval(maxf(0.0, seconds - 0.5))
	_fade.tween_property(_glow, "shader_parameter/paint:a", 0.0, minf(seconds, 0.5))
	_fade.tween_callback(func() -> void:
		_glow = null
		_cover())


## Legt über die ganze Gestalt, was gerade gilt: Aufblitzen geht vor dem Schein einer Fähigkeit.
func _cover() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not mesh is SwingArc and not mesh.get_parent() is MuzzleFlash:  # sonst wird aus Bogen und Feuer eine helle Fläche
			mesh.material_overlay = white if _since_flash < FLASH else _glow


## Bewegung zeigen. Eine zu Ende gelaufene Bewegung beginnt beim nächsten Aufruf von vorn.
func play(animation: String) -> void:
	if _animations == null or animation == _shown and _animations.is_playing():
		return
	if _animations.has_animation(animation):
		_shown = animation
		_animations.play(animation, 0.15)
