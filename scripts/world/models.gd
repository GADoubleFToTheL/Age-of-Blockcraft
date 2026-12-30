class_name Models
extends RefCounted
## Kleine Helfer für fertige 3D-Modelle (Figuren, Waffen und Gebäude-Teile).

const WEAPON_DIR: String = "res://assets/weapons/"
const CLOTH: String = "cloth"  ## so heißt im Modell das Material von Fahnen, Planen und Vorhängen
const FLAME: String = "flame"  ## so heißt im Modell das Material einer Flamme: Sie bewegt sich
const WINDOW: String = "window"  ## so heißt im Modell das Material der Fensterscheiben: Sie leuchten nachts
const SCAFFOLD: String = "site"  ## so heißt im Modell das Gerüst, das nur auf der Baustelle steht
const Z_CLIP: float = 0.1  ## siehe near
const SITE_SHADER: Shader = preload("res://assets/buildings/site.gdshader")
const HOUSE_SHADER: Shader = preload("res://assets/buildings/house.gdshader")
const FLAME_SHADER: Shader = preload("res://assets/blocks/flame.gdshader")
const EMBERS: Color = Color(0.3, 0.42, 0.7)  ## Auf der Baustelle ist das Feuer noch aus, Kristalle sind blau, leuchten aber nicht

static var _cloths: Dictionary[Color, BaseMaterial3D] = {}  ## Volksfarbe -> Stoff; alle Häuser haben dasselbe Bild, deshalb teilen sie ihn
static var _sites: Dictionary[BaseMaterial3D, ShaderMaterial] = {}  ## Oberfläche aus der Datei -> dieselbe auf der Baustelle
static var _houses: Dictionary[BaseMaterial3D, ShaderMaterial] = {}  ## und am fertigen Haus
static var _as_loaded: Dictionary[String, Material] = {}  ## Name -> Oberfläche, wie sie aus der Datei kam, siehe open
static var _near: Dictionary[Shader, Shader] = {}  ## Shader -> derselbe für die Ich-Sicht, siehe near


## Lädt ein Modell; null, wenn die Datei fehlt. Jede Fläche ist nur von vorn zu sehen: Die Dateien verlangen „von beiden Seiten“, bei dünnen
## Teilen liegen Außen- und Innenfarbe aber genau aufeinander, und beide flimmerten durcheinander (so war das Dach der Schmiede rot-grau).
## Jedes ist gleich gestrichen wie ein fertiges Haus: nachts grauer, im Stollen dunkel, so wie die Welt ringsum.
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
			mesh.set_surface_override_material(surface, _surface_of(material, true))
	return root


## Waffe, Werkzeug oder Geschoss aus assets/weapons/; null, wenn kein Name genannt ist oder die Datei fehlt.
## Alle Modelle: Griff im Nullpunkt, Lauf oder Schneide nach -Z, Stiel und Oberseite nach +Y.
static func weapon(model: String) -> Node3D:
	return open(WEAPON_DIR + model + ".glb")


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


## Gegenstand in der Ich-Sicht. Nur dieses eine Modell ändert sich, die Oberflächen selbst teilen sich alle.
static func show_in_front(root: Node3D) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface).duplicate() as ShaderMaterial
			material.shader = near(material.shader)
			mesh.set_surface_override_material(surface, material)


## Derselbe Shader für die Ich-Sicht: Er zeichnet, als wäre alles näher, damit es nicht in der Wand verschwindet, wenn man direkt davor steht.
static func near(shader: Shader) -> Shader:
	if not _near.has(shader):
		_near[shader] = Shader.new()
		_near[shader].code = shader.code.replace("void vertex() {", "void vertex() {\n\tZ_CLIP_SCALE = %s;" % Z_CLIP)
	return _near[shader]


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
			surface.set_shader_parameter("window", float(material.resource_name == WINDOW))
		surface.set_meta("own", material)
		surfaces[material] = surface
	return surfaces[material]
