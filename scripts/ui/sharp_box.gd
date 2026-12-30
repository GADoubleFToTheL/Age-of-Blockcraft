@tool
class_name SharpBox
extends StyleBox
## Neun-Felder-Rahmen aus einem dreifach feinen Bild: bleibt auch auf 4K scharf. StyleBoxTexture zeichnet jeden Bildpunkt 1:1.
## Die Mitte wird gestreckt, aber nie gestaucht: Ist die Fläche kleiner als das Bild, fehlt ein Stück davon. Zusammengedrückt verschwimmt der Rand.
const DENSITY: float = 3.0
const COARSE: float = 1.5  ## so fein ist ground: ruhiger Grund, halb so fein reicht und braucht ein Viertel des Speichers
const UNDER: float = 12.0  ## so weit liegt der Rand von ground unter den Hölzern des Rahmens
@export var texture: Texture2D
@export var ground: Texture2D  ## liegt unter dem Bild und wird gekachelt statt gestreckt: die Bretterwand der Fenster
@export var edge := Vector4(12, 12, 12, 12)  ## links, oben, rechts, unten: was nicht gestreckt wird, in Bildpunkten der Grundgröße
@export var tint := Color.WHITE


func _draw(canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	if ground != null:
		var wall: Rect2 = rect.grow(-UNDER)
		RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D(0.0, Vector2.ONE / COARSE, 0.0, wall.position))
		RenderingServer.canvas_item_add_texture_rect(canvas_item, Rect2(Vector2.ZERO, wall.size * COARSE), ground.get_rid(), true)
		RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D.IDENTITY)
	var picture: Vector2 = texture.get_size() / DENSITY
	for column: Vector4 in _strips(rect.position.x, rect.size.x, edge.x, edge.z, picture.x):
		for row: Vector4 in _strips(rect.position.y, rect.size.y, edge.y, edge.w, picture.y):
			RenderingServer.canvas_item_add_texture_rect_region(canvas_item, Rect2(column.x, row.x, column.y, row.y), texture.get_rid(),
				Rect2(Vector2(column.z, row.z) * DENSITY, Vector2(column.w, row.w) * DENSITY), tint)


## Eine Richtung in drei Streifen (Rand, Mitte, Rand), je: wo, wie lang, wo im Bild, wie lang im Bild.
static func _strips(at: float, length: float, before: float, after: float, picture: float) -> Array[Vector4]:
	var fit: float = minf(1.0, length / (before + after))  # winzig, z. B. ein fast leerer Balken: beide Ränder schmaler
	var middle: float = maxf(0.0, length - before - after)
	return [Vector4(at, before * fit, 0.0, before), Vector4(at + before, middle, before, minf(middle, picture - before - after)),
		Vector4(at + length - after * fit, after * fit, picture - after, after)]
