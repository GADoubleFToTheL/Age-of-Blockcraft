class_name ItemSlot
extends PanelContainer
## Ein Feld der Schnellleiste bzw. des Inventars: Bild des Gegenstands, Anzahl, Name als Tooltip.
## Benutztes Werkzeug zeigt unten einen Balken: wie viel Haltbarkeit noch übrig ist.
## Das Bild nennt items.json als "icon" (Datei unter assets/, ohne .png); ohne Bild bleibt das Farbfeld.

const SLOT_SIZE: Vector2 = Vector2(48, 48)
const ICON_DIR: String = "res://assets/"
const BORDER_NORMAL: Color = Color(0.3, 0.19, 0.1)
const BORDER_SELECTED: Color = Color.WHITE
const BORDER_ENCHANTED: Color = Color(0.65, 0.4, 1.0)  ## violett: Gegenstand ist verzaubert

var _swatch: ColorRect
var _icon: TextureRect
var _count: Label
var _wear: ProgressBar  ## Haltbarkeit; nur sichtbar, wenn das Stück schon benutzt ist
var _wear_fill: StyleBoxFlat
var _style: StyleBoxFlat
var _enchanted: bool = false
var _highlighted: bool = false


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = make_style()
	add_theme_stylebox_override("panel", _style)

	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(28, 28)
	_swatch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_swatch)

	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_count = Label.new()
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count.size_flags_vertical = Control.SIZE_FILL  # ein Label säße sonst in der Mitte, quer über dem Bild
	_count.add_theme_constant_override("outline_size", 4)
	_count.add_theme_color_override("font_outline_color", Color.BLACK)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)

	_wear = ProgressBar.new()
	_wear.show_percentage = false
	_wear.custom_minimum_size.y = 4.0
	_wear.size_flags_vertical = Control.SIZE_SHRINK_END
	_wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wear.visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.8)
	_wear.add_theme_stylebox_override("background", back)
	_wear_fill = StyleBoxFlat.new()
	_wear.add_theme_stylebox_override("fill", _wear_fill)
	add_child(_wear)


## Aussehen eines Feldes; die Fähigkeiten daneben (AbilitySlot) sehen genauso aus.
static func make_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.05, 0.75)
	style.border_color = BORDER_NORMAL
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(4.0)
	return style


func show_slot(slot: Dictionary, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_icon.texture = null if slot.is_empty() else icon_of(items.get(slot["item"], {}))
	_swatch.visible = not slot.is_empty() and _icon.texture == null
	_enchanted = not slot.get("enchantments", {}).is_empty()
	_update_border()
	var full: int = Equipment.durability_of(slot, items)
	_wear.visible = full > 0 and int(slot.get("durability", full)) < full
	if _wear.visible:
		_wear.max_value = full
		_wear.value = int(slot["durability"])
		_wear_fill.bg_color = Color.RED.lerp(Color.GREEN, _wear.value / full)  # voll = grün, fast kaputt = rot
	if slot.is_empty():
		_count.text = ""
		tooltip_text = ""
		return
	var data: Dictionary = items.get(slot["item"], {})
	_swatch.color = Color.html(String(data.get("color", "#ff00ff")))
	_count.text = str(int(slot["count"])) if int(slot["count"]) > 1 else ""
	tooltip_text = tooltip(slot, items, enchantments)


## Bild eines Gegenstands aus items.json "icon"; null, wenn keins genannt ist oder die Datei fehlt.
static func icon_of(item: Dictionary) -> Texture2D:
	var path := ICON_DIR + String(item.get("icon", "")) + ".png"
	return load(path) as Texture2D if item.has("icon") and ResourceLoader.exists(path) else null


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
	var full: int = Equipment.durability_of(slot, items)
	if full > 0:
		text += "\nHaltbarkeit: %d von %d" % [int(slot.get("durability", full)), full]
	var magic: String = Enchanting.summary(slot, enchantments)
	return text if magic.is_empty() else text + "\nVerzaubert: " + magic


## Rahmen: weiß = gewählt/markiert, violett = verzaubert, sonst grau.
func set_highlighted(highlighted: bool) -> void:
	_highlighted = highlighted
	_update_border()


func _update_border() -> void:
	_style.border_color = BORDER_SELECTED if _highlighted else (BORDER_ENCHANTED if _enchanted else BORDER_NORMAL)
