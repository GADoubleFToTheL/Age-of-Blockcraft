class_name ItemSlot
extends PanelContainer
## Ein Feld der Schnellleiste bzw. des Inventars: Bild des Gegenstands, Anzahl, Name als Tooltip.
## Benutztes Werkzeug zeigt unten einen Balken: wie viel Haltbarkeit noch übrig ist.
## Das Bild nennt items.json als "icon" (Datei unter assets/, ohne .png); ohne Bild bleibt das Farbfeld.

const SLOT_SIZE: Vector2 = Vector2(48, 48)
const ICON_DIR: String = "res://assets/"
const GHOST: float = 0.35
const WORN := Color("d8392c")  ## Haltbarkeit unter einem Fünftel

var _swatch: ColorRect
var _icon: TextureRect
var _count: Label
var _wear: ProgressBar  ## Haltbarkeit; nur sichtbar, wenn das Stück schon benutzt ist
var _wear_fill: StyleBoxFlat
var _ring: Panel  ## heller Rand, wo gerade die Maus oder die Auswahl mit den Pfeiltasten steht; erst nach choosable()
var _counts_all: bool = false  ## auch „1“ und „0“ stehen da; siehe count_below
var _enchanted: bool = false
var _highlighted: bool = false


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme_type_variation = &"Slot"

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
	_count.theme_type_variation = &"HudLabel"  # die Zahl liegt auf dem Bild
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


## Im Regal des Lagers: kein eigener Rahmen, und die Zahl steht unter dem Bild auf dem Brett. Sie wird dort vierstellig und verdeckte es.
func count_below(picture: float) -> void:
	self_modulate.a = 0.0
	for shown: Control in [_icon, _swatch]:
		shown.custom_minimum_size.y = picture
		shown.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.theme_type_variation = &"TileLabel"
	_counts_all = true


## In einem Fenster: Das Feld nimmt Klicks an und lässt sich mit den Pfeiltasten wählen. corner: so rund ist sein Rand.
func choosable(corner: int = 6) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	var look := StyleBoxFlat.new()
	look.draw_center = false
	look.border_color = Color.WHITE
	look.set_border_width_all(2)
	look.set_corner_radius_all(corner)
	look.set_expand_margin_all(5.0)  # bis an den Rand des Felds: Ein Kind liegt so weit innen wie das Bild
	_ring = Panel.new()
	_ring.add_theme_stylebox_override("panel", look)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	add_child(_ring)
	for moved: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		moved.connect(_show_ring)


## Golden, wenn es mit den Pfeiltasten gewählt ist (true: ein Klick zählt nicht), hell unter der Maus. Geht das Fenster zu, während sie hier
## steht, meldet Godot das noch: Dann ist er weg, sonst leuchtete er beim nächsten Öffnen immer noch.
func _show_ring() -> void:
	_ring.visible = is_visible_in_tree() and (has_focus(true) or get_global_rect().has_point(get_global_mouse_position()))
	_ring.modulate = WindowFrame.GOLD if has_focus(true) else WindowFrame.TEXT


func show_slot(slot: Dictionary, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_icon.texture = null if slot.is_empty() else icon_of(items.get(slot["item"], {}))
	_swatch.visible = not slot.is_empty() and _icon.texture == null
	_fade(1.0)
	_enchanted = not slot.get("enchantments", {}).is_empty()
	_update_border()
	var full: int = Equipment.durability_of(slot, items)
	_wear.visible = full > 0 and int(slot.get("durability", full)) < full
	if _wear.visible:
		_wear.max_value = full
		_wear.value = int(slot["durability"])
		_wear_fill.bg_color = WindowFrame.DONE if _wear.ratio > 0.5 else WindowFrame.MISSING if _wear.ratio > 0.2 else WORN
	if slot.is_empty():
		_count.text = ""
		tooltip_text = ""
		return
	var data: Dictionary = items.get(slot["item"], {})
	_swatch.color = Color.html(String(data.get("color", "#ff00ff")))
	_count.text = str(int(slot["count"])) if int(slot["count"]) > 1 or _counts_all else ""
	tooltip_text = tooltip(slot, items, enchantments)


## Nur angedeutet: blasses Bild ohne Zahl (im Vorrat mit „0“), was hier liegen könnte. Das nächste show_slot zeigt wieder volle Farbe.
func show_ghost(item_id: String, items: Dictionary, strength: float = GHOST) -> void:
	show_slot({"item": item_id, "count": 0}, items)
	_fade(strength)


func _fade(strength: float) -> void:
	_icon.modulate.a = strength
	_swatch.modulate.a = strength


## Bild eines Gegenstands aus items.json "icon"; null, wenn keins genannt ist oder die Datei fehlt.
static func icon_of(item: Dictionary) -> Texture2D:
	var path := ICON_DIR + String(item.get("icon", "")) + ".png"
	return load(path) as Texture2D if item.has("icon") and ResourceLoader.exists(path) else null


## Name, bei Ausrüstung mit Art und wie viele Verzauberungen sie trägt, z. B. „Bronze-Spitzhacke (Werkzeug, Platz für 1 Verzauberung)“.
## Verzauberungen kommen in eine zweite Zeile, genauso die Forschungspunkte, die ein seltener Rohstoff bringt.
static func tooltip(slot: Dictionary, items: Dictionary, enchantments: Dictionary = {}) -> String:
	var data: Dictionary = items.get(slot["item"], {})
	var text: String = String(data.get("name", slot["item"]))
	var equipment: Dictionary = data.get("equipment", {})
	if equipment.is_empty():
		var points: float = float(data.get("research_value", 0.0))
		return text if points <= 0.0 else text + "\n" + GameData.say("Im Dorf-Vorrat je Stück %s %s") % [
			GameData.decimal(("%.2f" % points).trim_suffix("0")), GameData.say(BuildMode.POINTS["counted"][0 if points == 1.0 else 1])]
	var places: int = 0 if Program.demo else int(equipment.get("enchant_slots", 0))  # Verzaubern gibt es erst im vollen Spiel
	text += " (" + GameData.say(Equipment.SLOT_NAMES.get(equipment.get("slot", ""), "?"))
	if places > 0:
		text += ", " + (GameData.say("Platz für 1 Verzauberung") if places == 1 else GameData.say("Platz für %d Verzauberungen") % places)
	text += ")"
	var full: int = Equipment.durability_of(slot, items)
	if full > 0:
		text += "\n" + GameData.say("Haltbarkeit: %d von %d") % [int(slot.get("durability", full)), full]
	var magic: String = Enchanting.summary(slot, enchantments)
	return text if magic.is_empty() else text + "\n" + GameData.say("Verzaubert: %s") % magic


## Blau mit hellem Rand = gewählt, violetter Rand = verzaubert, sonst Holz.
func set_highlighted(highlighted: bool) -> void:
	_highlighted = highlighted
	_update_border()


func _update_border() -> void:
	theme_type_variation = &"SlotChosen" if _highlighted else &"SlotMagic" if _enchanted else &"Slot"
