class_name Models
extends RefCounted
## Kleine Helfer für fertige 3D-Modelle (Figuren, Waffen und Gebäude-Teile).

const WEAPON_DIR: String = "res://assets/weapons/"
const HEAD: String = "head"  ## so heißt im Modell das Material von Klinge oder Werkzeug-Kopf
const CLOTH: String = "cloth"  ## so heißt im Modell das Material von Fahnen, Planen und Vorhängen
const FLAME: String = "flame"  ## so heißt im Modell das Material einer Flamme: Sie bewegt sich
const SCAFFOLD: String = "site"  ## so heißt im Modell das Gerüst, das nur auf der Baustelle steht
const Z_CLIP: float = 0.1  ## siehe show_in_front
const SITE_SHADER: Shader = preload("res://assets/buildings/site.gdshader")
const HOUSE_SHADER: Shader = preload("res://assets/buildings/house.gdshader")
const FLAME_SHADER: Shader = preload("res://assets/blocks/flame.gdshader")
const EMBERS: Color = Color(0.3, 0.42, 0.7)  ## Auf der Baustelle ist das Feuer noch aus, Kristalle sind blau, leuchten aber nicht

static var _cloths: Dictionary[Color, BaseMaterial3D] = {}  ## Volksfarbe -> Stoff; alle Häuser haben dasselbe Bild, deshalb teilen sie ihn
static var _sites: Dictionary[BaseMaterial3D, ShaderMaterial] = {}  ## Oberfläche aus der Datei -> dieselbe auf der Baustelle
static var _houses: Dictionary[BaseMaterial3D, ShaderMaterial] = {}  ## und am fertigen Haus
static var _as_loaded: Dictionary[String, Material] = {}  ## Name -> Oberfläche, wie sie aus der Datei kam, siehe open
static var _shade: ImageTexture = ImageTexture.create_from_image(_pixel(1.0))  ## siehe shade


## Lädt ein Modell; null, wenn die Datei fehlt. Jede Fläche ist nur von vorn zu sehen: Die Dateien verlangen „von beiden Seiten“, bei dünnen
## Teilen liegen Außen- und Innenfarbe aber genau aufeinander, und beide flimmerten durcheinander (so war das Dach der Schmiede rot-grau).
static func open(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var root := (load(path) as PackedScene).instantiate() as Node3D
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			# Solange es die unveränderte Oberfläche gibt, behält Godot ihren Shader. Sonst übersetzte es ihn für jedes Modell neu, und das Spiel stand.
			if not _as_loaded.has(material.resource_name):
				_as_loaded[material.resource_name] = material.duplicate()
				_as_loaded[material.resource_name].get_rid()  # jetzt gleich, nicht erst nach den Änderungen am Original
			material.cull_mode = BaseMaterial3D.CULL_BACK
			# Gemalte Schatten stecken in den Farben der Ecken; beim Einlesen vergisst Godot 4.7 sie bei der ersten Fläche jedes Modells.
			material.vertex_color_use_as_albedo = mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR != 0
			shade(material)
	return root


## Waffen und alles in der Hand haben keinen eigenen Shader, der ihren Platz in der Welt kennt. Sie teilen sich einen Bildpunkt mit dem Licht dort,
## wo die Kamera ist (set_shade): So leuchtet unter der Erde nichts heraus.
static func shade(material: BaseMaterial3D) -> void:
	material.ao_enabled = true
	material.ao_texture = _shade


static func set_shade(light: float) -> void:
	_shade.update(_pixel(light))


static func _pixel(light: float) -> Image:
	var image := Image.create_empty(1, 1, false, Image.FORMAT_L8)
	image.fill(Color(light, light, light))
	return image


## Waffe, Werkzeug oder Geschoss aus assets/weapons/; null, wenn kein Name genannt ist oder die Datei fehlt.
## color färbt nur Klinge oder Kopf – so reicht ein Modell für Holz, Stein, Bronze und Eisen. Schusswaffen haben keinen.
## Ohne color behält er die Farbe des Modells.
## Alle Modelle: Griff im Nullpunkt, Lauf oder Schneide nach -Z, Stiel und Oberseite nach +Y.
static func weapon(model: String, color: Color = Color.TRANSPARENT) -> Node3D:
	var result: Node3D = open(WEAPON_DIR + model + ".glb")
	if result != null and color != Color.TRANSPARENT:
		_change_materials(result, func(material: BaseMaterial3D) -> void:
			if material.resource_name == HEAD:
				material.albedo_color = color)
	return result


## Mündung einer Schusswaffe in ihren eigenen Maßen: die Mitte ihrer vordersten Punkte.
static func muzzle_of(root: Node3D) -> Vector3:
	var front := AABB()
	var limit: float = bounds_of(root).position.z + 0.01
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for point: Vector3 in mesh.mesh.get_faces():
			point = mesh.transform * point if mesh != root else point
			if point.z <= limit:
				front = AABB(point, Vector3.ZERO) if first else front.expand(point)
				first = false
	return front.get_center()


## Gegenstand in der Ich-Sicht: er wird gezeichnet, als wäre er näher, damit er nicht in der Wand verschwindet,
## wenn man direkt davor steht.
static func show_in_front(root: Node3D) -> void:
	_change_materials(root, draw_in_front)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			if mesh.get_active_material(surface).resource_name == FLAME:
				var flame := ShaderMaterial.new()
				flame.shader = FLAME_SHADER
				flame.set_shader_parameter("nearer", Z_CLIP)
				mesh.set_surface_override_material(surface, flame)


static func draw_in_front(material: BaseMaterial3D) -> void:
	material.use_z_clip_scale = true
	material.z_clip_scale = Z_CLIP


## Der Platz, den alle Teile unter "root" zusammen einnehmen, in den Maßen von "root".
static func bounds_of(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var to_root := Transform3D()
		var node: Node3D = mesh
		while node != root:
			to_root = node.transform * to_root
			node = node.get_parent() as Node3D
		var box: AABB = to_root * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


## Färbt am Haus nur den Stoff in der Volksfarbe. false, wenn es keinen hat.
static func dye(root: Node3D, color: Color) -> bool:
	var found := false
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material.resource_name != CLOTH:
				continue
			if not _cloths.has(color):
				_cloths[color] = material.duplicate()
				_cloths[color].albedo_color = color
			mesh.set_surface_override_material(surface, _cloths[color])
			found = true
	return found


## Zeigt ein Haus als Baustelle mit Gerüst: Es steht erst bis zur Höhe built.y, der Dachrand jenseits von built.x und built.z kommt zuletzt.
## finished: Gerüst weg, und das Haus ist ganz da.
static func show_site(root: Node3D, built: Vector3, finished: bool) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var scaffold: bool = mesh.name == SCAFFOLD
		mesh.visible = not (scaffold and finished)
		mesh.set_instance_shader_parameter("built", Vector3.ONE * 99.0 if scaffold else built)
		for surface: int in mesh.mesh.get_surface_count():
			var material: Material = mesh.get_active_material(surface)
			mesh.set_surface_override_material(surface, _surface_of(material.get_meta("own", material), finished))


## Die Oberfläche aus der Datei als Baustelle oder fertiges Haus, eine für alle Häuser. Unter "own" steht, woraus sie entstand.
static func _surface_of(material: BaseMaterial3D, finished: bool) -> ShaderMaterial:
	var surfaces: Dictionary[BaseMaterial3D, ShaderMaterial] = _houses if finished else _sites
	if not surfaces.has(material):
		var surface := ShaderMaterial.new()
		surface.shader = FLAME_SHADER if material.resource_name == FLAME else HOUSE_SHADER if finished else SITE_SHADER
		surface.set_shader_parameter("painting", material.albedo_texture)
		surface.set_shader_parameter("relief", material.normal_texture)
		surface.set_shader_parameter("dye", EMBERS if material.emission_enabled and not finished else material.albedo_color)
		if finished:
			surface.set_shader_parameter("glow", float(material.emission_enabled))
		surface.set_meta("own", material)
		surfaces[material] = surface
	return surfaces[material]


## Ändert die Materialien nur dieses einen Modells (die Vorlage teilen sich alle, deshalb eigene Kopien).
static func _change_materials(root: Node3D, change: Callable) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface).duplicate() as BaseMaterial3D
			change.call(material)
			mesh.set_surface_override_material(surface, material)
