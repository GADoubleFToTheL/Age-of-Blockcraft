class_name FittedScroll
extends ScrollContainer
## Rollbereich, so groß wie sein Inhalt, aber höchstens 90 % der Breite und tall (60 %) der Höhe des Bildes. Ein ScrollContainer allein
## wäre winzig, weil er die Größe seines Inhalts nicht weitermeldet.

const BAR: float = 16.0  ## Rollbalken (10) und die Lücke davor (theme.tres)

var _tall: float


func _init(content: Control, tall: float = 0.6) -> void:
	_tall = tall
	add_child(content)
	content.minimum_size_changed.connect(_fit)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var content: Vector2 = (get_child(0) as Control).get_combined_minimum_size()
	var room: Vector2 = get_viewport_rect().size * Vector2(0.9, _tall)
	var bars := Vector2(BAR if content.y > room.y else 0.0, BAR if content.x > room.x else 0.0)  # der Balken rechts und der unten
	custom_minimum_size = (content + bars).min(room)
