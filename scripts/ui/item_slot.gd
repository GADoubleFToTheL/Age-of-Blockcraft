class_name ItemSlot
extends PanelContainer
## Ein Feld der Schnellleiste bzw. des Inventars: Farbfeld des Gegenstands, Anzahl, Name als Tooltip.

const SLOT_SIZE: Vector2 = Vector2(48, 48)
const BORDER_NORMAL: Color = Color(0.3, 0.3, 0.3)
const BORDER_SELECTED: Color = Color.WHITE
const BORDER_ENCHANTED: Color = Color(0.65, 0.4, 1.0)  ## violett: Gegenstand ist verzaubert

var _swatch: ColorRect
var _count: Label
var _style: StyleBoxFlat
var _enchanted: bool = false
var _highlighted: bool = false


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0, 0, 0, 0.5)
	_style.border_color = BORDER_NORMAL
	_style.set_border_width_all(2)
	add_theme_stylebox_override("panel", _style)

	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(28, 28)
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_swatch)

	_count = Label.new()
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count.add_theme_constant_override("outline_size", 4)
	_count.add_theme_color_override("font_outline_color", Color.BLACK)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)


func show_slot(slot: Dictionary, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_swatch.visible = not slot.is_empty()
	_enchanted = not slot.get("enchantments", {}).is_empty()
	_update_border()
	if slot.is_empty():
		_count.text = ""
		tooltip_text = ""
		return
	var data: Dictionary = items.get(slot["item"], {})
	_swatch.color = Color.html(String(data.get("color", "#ff00ff")))
	_count.text = str(slot["count"]) if int(slot["count"]) > 1 else ""
	tooltip_text = tooltip(slot, items, enchantments)


## Name, bei Ausrüstung mit Art und Plätzen für Verzauberungen, z. B. „Bronze-Spitzhacke (Werkzeug, 1 Platz)“.
## Verzauberungen kommen in eine zweite Zeile.
static func tooltip(slot: Dictionary, items: Dictionary, enchantments: Dictionary = {}) -> String:
	var data: Dictionary = items.get(slot["item"], {})
	var text: String = String(data.get("name", slot["item"]))
	var equipment: Dictionary = data.get("equipment", {})
	if equipment.is_empty():
		return text
	var places: int = int(equipment.get("enchant_slots", 0))
	text = "%s (%s, %d %s)" % [text, Equipment.SLOT_NAMES.get(equipment.get("slot", ""), "?"), places,
		"Platz" if places == 1 else "Plätze"]
	var magic: String = Enchanting.summary(slot, enchantments)
	return text if magic.is_empty() else text + "\nVerzaubert: " + magic


## Rahmen: weiß = gewählt/markiert, violett = verzaubert, sonst grau.
func set_highlighted(highlighted: bool) -> void:
	_highlighted = highlighted
	_update_border()


func _update_border() -> void:
	_style.border_color = BORDER_SELECTED if _highlighted else (BORDER_ENCHANTED if _enchanted else BORDER_NORMAL)
