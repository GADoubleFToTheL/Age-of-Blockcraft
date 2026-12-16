class_name BlockLibrary
extends RefCounted
## Baut die Voxel-Block-Bibliothek aus data/blocks.json.
## ID 0 = Luft, danach die Blöcke in der Reihenfolge der Datei.
## shortcut: IDs hängen von der Reihenfolge in blocks.json ab, bei Spielständen (Speichern) feste IDs einführen.
##
## Aussehen: "texture" in blocks.json nennt Bilder aus assets/blocks/ (ohne .png) –
## entweder ein Name für alle Seiten oder {"top": .., "side": .., "bottom": ..}.
## Ohne "texture" – oder wenn ein genanntes Bild fehlt – bleibt der Block einfarbig ("color").

const AIR_ID: int = 0
const TILE_DIR: String = "res://assets/blocks/"
const TILE_PIXELS: int = 128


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


static func _name(value: Variant) -> String:
	return value if value is String else ""  # null oder eine Zahl in den Daten = kein Bild


## Alle Bilder des Texturblatts. Platz 0 ist ein weißes Feld für einfarbige Blöcke.
static func tile_names(blocks: Dictionary) -> Array[String]:
	var names: Array[String] = [""]
	for block_id: String in blocks:
		for tile_name: String in faces_of(blocks[block_id]):
			if not names.has(tile_name):
				names.append(tile_name)
	return names


## Spalten des (quadratischen) Texturblatts. Zweierpotenz, damit verkleinerte Fassungen nicht ineinanderlaufen.
static func atlas_columns(tile_count: int) -> int:
	return nearest_po2(ceili(sqrt(float(tile_count))))


static func build(blocks: Dictionary) -> VoxelBlockyLibrary:
	var names := tile_names(blocks)
	var columns := atlas_columns(names.size())
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _atlas(names, columns)
	# shortcut: ganz flach gesehene ferne Flächen (ab etwa 45 Blöcken) verlaufen leicht zu einem Mischton, weil die kleinsten
	# Verkleinerungen des Blatts mehrere Bilder mischen. Der anisotrope Filter hilft nicht: er zieht helle Linien an jede Blockkante.
	# Wenn es stört: eigener Shader, der die Verkleinerung auf ein Bild je Feld begrenzt.
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS

	var air := VoxelBlockyModelEmpty.new()
	air.resource_name = "air"
	var models: Array[VoxelBlockyModel] = [air]
	for block_id: String in blocks:
		var faces := faces_of(blocks[block_id])
		var textured := is_textured(blocks[block_id])
		var cube := VoxelBlockyModelCube.new()
		cube.resource_name = block_id
		cube.color = Color.WHITE if textured else Color(blocks[block_id].get("color", "#ff00ff"))
		cube.atlas_size_in_tiles = Vector2i(columns, columns)
		for side: int in VoxelBlockyModel.SIDE_COUNT:
			var face := 1
			if side == VoxelBlockyModel.SIDE_POSITIVE_Y:
				face = 0
			elif side == VoxelBlockyModel.SIDE_NEGATIVE_Y:
				face = 2
			var index := names.find(faces[face]) if textured else 0  # Feld 0 ist weiß
			cube.set_tile(side, Vector2i(index % columns, index / columns))
		cube.set_material_override(0, material)
		models.append(cube)

	var library := VoxelBlockyLibrary.new()
	library.models = models
	library.bake()
	return library


static func _atlas(names: Array[String], columns: int) -> ImageTexture:
	var atlas := Image.create(columns * TILE_PIXELS, columns * TILE_PIXELS, false, Image.FORMAT_RGBA8)
	atlas.fill(Color.WHITE)
	for index: int in names.size():
		var path := TILE_DIR + names[index] + ".png"
		if names[index] == "" or not ResourceLoader.exists(path):
			continue
		var tile := (load(path) as Texture2D).get_image()
		tile.decompress()
		tile.convert(Image.FORMAT_RGBA8)
		tile.resize(TILE_PIXELS, TILE_PIXELS, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(tile, Rect2i(0, 0, TILE_PIXELS, TILE_PIXELS), Vector2i(index % columns, index / columns) * TILE_PIXELS)
	atlas.generate_mipmaps()
	return ImageTexture.create_from_image(atlas)
