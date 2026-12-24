@tool
class_name SharpBox
extends StyleBox
## Neun-Felder-Rahmen aus einem dreifach feinen Bild: bleibt auch auf 4K scharf. StyleBoxTexture zeichnet jeden Bildpunkt 1:1.
const DENSITY: float = 3.0
@export var texture: Texture2D
@export var edge := Vector4(12, 12, 12, 12)  ## links, oben, rechts, unten: was nicht gestreckt wird, in Bildpunkten der Grundgröße
@export var tint := Color.WHITE

func _draw(canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D().scaled(Vector2.ONE / DENSITY))
	RenderingServer.canvas_item_add_nine_patch(canvas_item, Rect2(rect.position * DENSITY, rect.size * DENSITY), Rect2(Vector2.ZERO, texture.get_size()),
		texture.get_rid(), Vector2(edge.x, edge.y) * DENSITY, Vector2(edge.z, edge.w) * DENSITY, RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D())
