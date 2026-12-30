class_name BlockLibrary
extends RefCounted
## Baut die Voxel-Block-Bibliothek aus data/blocks.json.
## ID 0 = Luft, danach die Blöcke in der Reihenfolge der Datei.
## shortcut: IDs hängen von der Reihenfolge in blocks.json ab, bei Spielständen (Speichern) feste IDs einführen.
##
## Aussehen: "texture" in blocks.json nennt Bilder aus assets/blocks/ (ohne .png) –
## entweder ein Name für alle Seiten oder {"top": .., "side": .., "bottom": ..}.
## Eine Bilddatei enthält eine oder mehrere Fassungen untereinander (256 breit, je 256 hoch), das Gelände mischt sie.
## Gleicher Name mit „_n“ am Ende: das Relief dazu (Neigung und Rauheit), damit Licht und Schatten auf der Fläche spielen.
## Ohne "texture" – oder wenn ein genanntes Bild fehlt – bleibt der Block einfarbig ("color").
## "model" (z. B. die Fackel) nennt stattdessen ein Modell aus demselben Ordner: Ihn zeichnet Lights, hier ist er leer.
## "mesh" (Gras, Blumen, Steinchen) nennt auch ein Modell, das zeichnet aber das Gelände mit: So kosten Tausende davon wenig.
## "twigs" (Laub) nennt ein Modell mit Blattballen, die über die Kanten des Würfels hinausstehen, siehe _leafy.
## "worn" nennt das Bild, das die Oberseite zeigt, wo der Boden ausgetreten ist (WornGround). Ohne läuft sich dort nichts ab.
## "material" (Wasser, Glas) nennt einen eigenen Shader und das Bild dazu, durch so einen Block sieht man hindurch. "height": er ist niedriger als ein Block.
## Gezeichnet wird mit assets/blocks/blocks.gdshader. Die Bilder malt tools/malen/bloecke.py.

const AIR_ID: int = 0
const TILE_DIR: String = "res://assets/blocks/"
const TILE_PIXELS: int = 256
const SHADER: Shader = preload("res://assets/blocks/blocks.gdshader")
const PLANTS: Shader = preload("res://assets/blocks/plants.gdshader")
const FLAT: Color = Color(0.5, 0.5, 1.0)  ## Relief ohne Neigung, ganz rau
const THIN_LAYER: int = 4  ## Kollisions-Ebene der Fackeln und Pflanzen: Nur wer abbaut oder setzt, trifft sie
const PLANT_LAYER: int = 2  ## Stamm und Laub liegen auf einer eigenen Kollisions-Ebene: WorldAccess.raycast kann durch sie hindurchzielen
const TREE_REACH: float = 33.0  ## so weit kann ein Baum von einem Gebäude weg stehen und es in der Karte noch verdecken, siehe map.gdshaderinc
const NO_TREE: Color = Color(0.0, 0.0, -1000.0, 0.0)
## Wie durchsichtig ein Block mit "material" ist (0 = gar nicht, 1 = Stamm und Laub): Hinter ihm bleibt gezeichnet, was weniger durchsichtig ist.
const CLEAR: Dictionary[String, int] = {"water": 2, "glass": 3}

static var _material: ShaderMaterial  ## aller Blöcke
static var _places: Dictionary[String, int] = {}  ## Bild-Name -> Platz der ersten Fassung im Stapel
static var _map_shaders: Dictionary[Shader, Shader] = {}  ## dieselben Shader mit MAP, für die Kartenansicht
static var _meshes: ShaderMaterial  ## aller Blöcke mit "mesh"
static var _twigs: bool = true  ## siehe set_twigs


## Bild-Namen eines Blocks: [oben, Seite, unten]. Leer = einfarbig.
static func faces_of(block: Dictionary) -> Array[String]:
	var texture: Variant = block.get("texture", "")
	if texture is Dictionary:
		var side := _name(texture.get("side"))
		return [_name(texture.get("top", side)), side, _name(texture.get("bottom", side))]
	return [_name(texture), _name(texture), _name(texture)]


## Gibt es alle drei Bilder des Blocks? Sonst zeigt er seine Farbe statt eines weißen Würfels.
static func is_textured(block: Dictionary) -> bool:
	return faces_of(block).all(func(tile_name: String) -> bool: return ResourceLoader.exists(TILE_DIR + tile_name + ".png"))


## Alle Bilder als Stapel, für alles, was aussehen soll wie ein Stück von einem Block. null, solange noch keine Welt da war.
static func picture_stack() -> Texture2DArray:
	return null if _material == null else _material.get_shader_parameter("pictures")


## Platz im Stapel für das Bild irgendeiner Seite dieses Blocks. 0 = Er hat nur seine Farbe.
static func any_side(block: Dictionary) -> int:
	var sides: Array = faces_of(block).map(func(tile_name: String) -> int: return _places.get(tile_name, 0))
	return 0 if 0 in sides else sides.pick_random()


static func _name(value: Variant) -> String:
	return value if value is String else ""  # null oder eine Zahl in den Daten = kein Bild


## Alle Bilder, jedes einmal. Platz 0 ist ein weißes Feld für einfarbige Blöcke.
static func tile_names(blocks: Dictionary) -> Array[String]:
	var names: Array[String] = [""]
	for block_id: String in blocks:
		for tile_name: String in faces_of(blocks[block_id]):
			if not names.has(tile_name):
				names.append(tile_name)
	for block_id: String in blocks:
		if not names.has(_name(blocks[block_id].get("worn"))):
			names.append(blocks[block_id]["worn"])
	return names


static func build(blocks: Dictionary) -> VoxelBlockyLibrary:
	var pictures: Array[Image] = [_plain(Color.WHITE)]
	var reliefs: Array[Image] = [_plain(FLAT)]
	var variants := PackedInt32Array([1])
	var plants := PackedInt32Array()
	var worn := PackedInt32Array()
	_places = {}
	for tile_name: String in tile_names(blocks):
		var tiles := _tiles(tile_name)
		if tiles.is_empty():
			_places[tile_name] = 0
			continue
		var bumps := _tiles(tile_name + "_n")
		_places[tile_name] = pictures.size()
		for index: int in tiles.size():
			pictures.append(tiles[index])
			reliefs.append(bumps[index] if index < bumps.size() else _plain(FLAT))
			variants.append(tiles.size())
	plants.resize(pictures.size())
	worn.resize(pictures.size())
	for block_id: String in blocks:
		var faces: Array[String] = faces_of(blocks[block_id])
		if _places[faces[0]] > 0:
			worn[_places[faces[0]]] = _places[_name(blocks[block_id].get("worn"))]
			if blocks[block_id].has("worn") and faces[1] != faces[0]:  # an der Seite kommt dort zum Vorschein, was unten ist
				worn[_places[faces[1]]] = _places[faces[2]]
		if blocks[block_id].get("plant", false):
			for tile_name: String in faces_of(blocks[block_id]):
				if _places[tile_name] > 0:  # 0: Das Bild fehlt, das weiße Feld gehört allen
					plants[_places[tile_name]] = 2 if blocks[block_id].has("twigs") else 1
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_material = material
	if _map_shaders.is_empty():
		for shader: Shader in [SHADER, PLANTS]:
			_map_shaders[shader] = Shader.new()
			_map_shaders[shader].code = shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define MAP")
	material.set_shader_parameter("pictures", _stack(pictures))
	material.set_shader_parameter("reliefs", _stack(reliefs))
	material.set_shader_parameter("patches", _patches())
	material.set_shader_parameter("layers", pictures.size())
	material.set_shader_parameter("variants", variants)
	material.set_shader_parameter("plants", plants)
	material.set_shader_parameter("worn", worn)

	_meshes = ShaderMaterial.new()
	_meshes.shader = PLANTS
	_meshes.set_shader_parameter("painting", load(TILE_DIR + "plants.png"))
	_meshes.set_shader_parameter("patches", material.get_shader_parameter("patches"))
	set_twigs(_twigs)
	_meshes.render_priority = -1  # vor allem wirklich Durchsichtigen: Sonst stünde Gras vor dem Rauch, der es verdeckt

	var air := VoxelBlockyModelEmpty.new()
	air.resource_name = "air"
	var models: Array[VoxelBlockyModel] = [air]
	for block_id: String in blocks:
		if blocks[block_id].has("model"):  # gezeichnet wird er in Lights
			var thin := VoxelBlockyModelEmpty.new()
			thin.resource_name = block_id
			thin.color = Color(blocks[block_id]["color"])
			thin.collision_mask = THIN_LAYER
			thin.collision_aabbs = [_mesh_of(blocks[block_id]["model"]).get_aabb()]
			models.append(thin)
			continue
		if blocks[block_id].has("mesh"):
			models.append(_small_mesh(block_id, blocks[block_id]))
			continue
		if blocks[block_id].has("material"):
			models.append(_clear_cube(block_id, blocks[block_id]))
			continue
		var faces := faces_of(blocks[block_id])
		var textured := is_textured(blocks[block_id])
		var cube := VoxelBlockyModelCube.new()
		cube.resource_name = block_id
		var plant: bool = blocks[block_id].get("plant", false)
		cube.collision_mask = PLANT_LAYER if plant else 1
		cube.transparency_index = int(plant)  # der Boden bekommt auch unter Bäumen eine Fläche, sonst klafft dort in der Karte ein Loch
		cube.color = Color.WHITE if textured else Color(blocks[block_id].get("color", "#ff00ff"))
		cube.atlas_size_in_tiles = Vector2i(pictures.size(), 1)  # der Shader macht daraus wieder den Platz im Stapel
		for side: int in VoxelBlockyModel.SIDE_COUNT:
			var face := 1
			if side == VoxelBlockyModel.SIDE_POSITIVE_Y:
				face = 0
			elif side == VoxelBlockyModel.SIDE_NEGATIVE_Y:
				face = 2
			cube.set_tile(side, Vector2i(_places[faces[face]] if textured else 0, 0))  # Feld 0 ist weiß
		cube.set_material_override(0, material)
		models.append(_leafy(cube, _mesh_of(blocks[block_id]["twigs"])) if blocks[block_id].has("twigs") else cube)

	var library := VoxelBlockyLibrary.new()
	library.models = models
	library.bake()
	return library


## Gras, Blume, Steinchen: ein kleines Netz in seiner Zelle. Der Shader dreht es, darum ist der Zielkasten nach allen Seiten gleich breit.
static func _small_mesh(block_id: String, block: Dictionary) -> VoxelBlockyModelMesh:
	var small := VoxelBlockyModelMesh.new()
	small.resource_name = block_id
	small.mesh = _mesh_of(block["mesh"])
	small.color = Color(block["color"])
	small.transparency_index = 4  # siehe CLEAR: Der Boden darunter bleibt gezeichnet
	small.collision_mask = THIN_LAYER
	small.collision_aabbs = [AABB(Vector3(0.2, 0.0, 0.2), Vector3(0.6, small.mesh.get_aabb().end.y, 0.6))]
	small.set_material_override(0, _meshes)
	small.set_mesh_collision_enabled(0, false)
	return small


## Laub: derselbe Würfel, dazu vor jeder Seite ein Blattballen, der über die Kanten hinaussteht. Er liegt genau in ihrer Ebene, darum lässt das
## Gelände ihn mit ihr weg, wenn dort ein Block steht. Erst der Shader hebt ihn an.
static func _leafy(cube: VoxelBlockyModelCube, twigs: Mesh) -> VoxelBlockyModelMesh:
	var library := VoxelBlockyLibrary.new()
	library.models = [VoxelBlockyModelEmpty.new(), cube]
	library.bake()
	var mesher := VoxelMesherBlocky.new()
	mesher.library = library
	var alone := VoxelBuffer.new()  # der Block liegt darin genau zwischen 0 und 1
	alone.create(3, 3, 3)
	alone.set_voxel(1, 1, 1, 1, VoxelBuffer.CHANNEL_TYPE)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesher.build_mesh(alone, []).surface_get_arrays(0))
	var leaves: Array = twigs.surface_get_arrays(0)
	var inward := PackedFloat32Array()  # Zur Mitte des Blocks. Die Tangente sagt es dem Shader, denn die Normale setzt das Gelände selbst
	for corner: Vector3 in leaves[Mesh.ARRAY_VERTEX]:
		var way: Vector3 = (Vector3.ONE * 0.5 - corner).normalized()
		inward.append_array([way.x, way.y, way.z, 1.0])
	leaves[Mesh.ARRAY_TANGENT] = inward
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaves)
	var leafy := VoxelBlockyModelMesh.new()
	leafy.resource_name = cube.resource_name
	leafy.mesh = mesh
	leafy.color = cube.color
	leafy.transparency_index = cube.transparency_index
	leafy.collision_mask = cube.collision_mask
	leafy.collision_aabbs = [AABB(Vector3.ZERO, Vector3.ONE)]
	leafy.set_material_override(0, cube.get_material_override(0))
	leafy.set_material_override(1, _meshes)
	leafy.set_mesh_collision_enabled(1, false)
	return leafy


static func _mesh_of(model: String) -> Mesh:
	var scene: Node = (load(TILE_DIR + model + ".glb") as PackedScene).instantiate()
	var mesh: Mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	return mesh


## Ein Block mit eigenem Shader. Ist er nicht fest, gehen Figuren und Strahlen hindurch. Ein niedriger ist ein Netz: Beim Würfel zählt die Oberseite
## auch tiefer als Außenseite und fehlte unter jedem Block darüber, unter einer Brücke läge ein trockenes Loch.
static func _clear_cube(block_id: String, block: Dictionary) -> VoxelBlockyModel:
	var look: String = block["material"]
	var material := ShaderMaterial.new()
	material.shader = load(TILE_DIR + look + ".gdshader")
	material.set_shader_parameter("painting", load(TILE_DIR + look + ".png"))
	material.render_priority = CLEAR[look] - 3  # erst das Wasser, dann das Glas: So sieht man den See durchs Fenster
	var cube: VoxelBlockyModel = VoxelBlockyModelMesh.new() if block.has("height") else VoxelBlockyModelCube.new()
	if cube is VoxelBlockyModelMesh:
		var box := BoxMesh.new()
		box.size.y = block["height"]
		var surface := SurfaceTool.new()
		surface.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(0.5, box.size.y / 2.0, 0.5)))
		cube.mesh = surface.commit()
	else:
		cube.atlas_size_in_tiles = Vector2i.ONE  # eine Seite zeigt das ganze Bild
	cube.resource_name = block_id
	cube.color = Color(block["color"])
	cube.transparency_index = CLEAR[look]
	cube.set_material_override(0, material)
	if not block.get("solid", true):
		cube.collision_mask = 0
		cube.set_mesh_collision_enabled(0, false)
	return cube


## Kartenansicht: Bäume, die ein Gebäude verdecken, fehlen dort. Das Nachsehen kostet Rechenzeit, darum gibt es dafür eine eigene Fassung der
## beiden Shader. Die Figur sieht immer die einfache. Gras und Blumen fehlen dort auch: Von so weit oben flimmerten sie nur.
static func set_map_view(on: bool) -> void:
	if _material != null:
		_material.shader = _map_shaders[SHADER] if on else SHADER
		_meshes.shader = _map_shaders[PLANTS] if on else PLANTS


## Ob die Kronen Blattballen zeigen ("twigs" bei "graphics" in data/settings.json). Im dichten Wald kosten sie ein Fünftel der Zeit je Bild.
static func set_twigs(on: bool) -> void:
	_twigs = on
	if _meshes != null:
		_meshes.set_shader_parameter("bare", not on)


## Stehen vor diesem Block Blattballen? Dann ist er breiter als sein Würfel.
static func has_twigs(block: Dictionary) -> bool:
	return _twigs and block.has("twigs")


## Sagt der Kartenansicht, wo Gebäude und Bäume stehen. Siehe roof_image und tree_image, corner: Blocksäule des ersten Bildpunkts.
static func show_roofs(roofs: Image, trees: Image, corner: Vector2i) -> void:
	if _material != null:
		var places: Dictionary = {"roofs": ImageTexture.create_from_image(roofs), "trees": ImageTexture.create_from_image(trees), "roofs_corner": Vector2(corner)}
		for place: String in places:
			_material.set_shader_parameter(place, places[place])
			_meshes.set_shader_parameter(place, places[place])


## Sagt Boden und Pflanzen, wo es ausgetreten ist. corner: Blocksäule des ersten Bildpunkts.
static func show_worn(tracks: Texture2D, corner: Vector2i) -> void:
	for material: ShaderMaterial in [_material, _meshes]:
		if material != null:
			material.set_shader_parameter("tracks", tracks)
			material.set_shader_parameter("tracks_corner", Vector2(corner))


## Gebäude von oben: ein Bildpunkt je Blocksäule, rot ihr Boden, grün ihr Dach. Rundum einen Block breiter, damit man auch sieht, wer davor steht.
static func roof_image(boxes: Array[AABB], corner: Vector2i, size: int) -> Image:
	var image := Image.create(size, size, false, Image.FORMAT_RGF)  # überall 0 und 0: nichts liegt dazwischen
	for margin: int in [1, 0]:  # erst alle Ränder, damit keiner das Haus nebenan überdeckt
		for box: AABB in boxes:
			var ground := Rect2i(Vector2i(floori(box.position.x), floori(box.position.z)) - corner, Vector2i(ceili(box.size.x), ceili(box.size.z)))
			image.fill_rect(ground.grow(margin), Color(box.position.y, box.end.y, 0.0))
	return image


## Alle Bäume, die ein Gebäude verdecken könnten: ein Bildpunkt je 8×8-Feld, rot und grün die Mitte des Stamms, blau das obere Ende der Krone, alpha
## ihre halbe Breite und ein bisschen mehr.
## Weiter weg wird nicht nachgesehen (alpha 0): Tausende Felder auszurechnen, würde beim Verschieben der Karte ruckeln.
static func tree_image(generator: WorldGenerator, boxes: Array[AABB], corner: Vector2i, size: int) -> Image:
	var cells := Rect2i(Vector2i.ZERO, Vector2i.ONE * (size / WorldGenerator.TREE_CELL))
	var image := Image.create(cells.size.x, cells.size.y, false, Image.FORMAT_RGBAF)
	image.fill(NO_TREE)
	for box: AABB in boxes:
		var near := Rect2(box.position.x - corner.x, box.position.z - corner.y, box.size.x, box.size.z).grow(TREE_REACH)
		var from := Vector2i((near.position / WorldGenerator.TREE_CELL).floor())
		var part: Rect2i = Rect2i(from, Vector2i((near.end / WorldGenerator.TREE_CELL).ceil()) - from).intersection(cells)
		for x: int in range(part.position.x, part.end.x):
			for z: int in range(part.position.y, part.end.y):
				if image.get_pixel(x, z).a == 0.0:
					var tree: Dictionary = generator.tree_in_cell(corner.x / WorldGenerator.TREE_CELL + x, corner.y / WorldGenerator.TREE_CELL + z)
					var base: Vector3i = tree.get("base", Vector3i.DOWN * 1000)
					image.set_pixel(x, z, Color(base.x + 0.5, base.z + 0.5, base.y + tree.get("top", 0) + 1.0, tree.get("reach", 0) + 0.6))
	return image


## Die Fassungen einer Bilddatei, leer wenn es die Datei nicht gibt.
static func _tiles(tile_name: String) -> Array[Image]:
	var tiles: Array[Image] = []
	var path := TILE_DIR + tile_name + ".png"
	if tile_name == "" or not ResourceLoader.exists(path):
		return tiles
	var sheet := (load(path) as Texture2D).get_image()
	sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var count: int = maxi(1, sheet.get_height() / sheet.get_width())
	sheet.resize(TILE_PIXELS, TILE_PIXELS * count)
	for index: int in count:
		var tile := sheet.get_region(Rect2i(0, index * TILE_PIXELS, TILE_PIXELS, TILE_PIXELS))
		tile.generate_mipmaps()
		tiles.append(tile)
	return tiles


static func _plain(color: Color) -> Image:
	var tile := Image.create(TILE_PIXELS, TILE_PIXELS, false, Image.FORMAT_RGBA8)
	tile.fill(color)
	tile.generate_mipmaps()
	return tile


static func _stack(images: Array[Image]) -> Texture2DArray:
	var stack := Texture2DArray.new()
	stack.create_from_images(images)
	return stack


## Weiche Flecken für die Farbunterschiede über viele Blöcke
static func _patches() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 1.0 / 24.0
	noise.fractal_octaves = 3
	var image := noise.get_seamless_image(128, 128)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
