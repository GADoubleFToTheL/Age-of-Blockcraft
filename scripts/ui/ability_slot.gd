class_name AbilitySlot
extends PanelContainer
## Feld einer Fähigkeit neben der Schnellleiste: Bild, Taste und Wartezeit. Blass, solange sie nicht gelernt ist oder die
## Energie nicht reicht; der Rand leuchtet, solange sie wirkt.

const ICON_DIR: String = "res://assets/abilities/"  ## Bild: "icon" der Fähigkeit in data/classes.json, ohne .png
const CORNER := Vector2(6, 8)  ## so weit hängt die Taste aus dem Feld

var _player: Player
var _id: String
var _color: Color
var _cost: float = 0.0
var _glow := ReferenceRect.new()  ## leuchtender Rand
var _icon := TextureRect.new()
var _wait := ProgressBar.new()  ## dunkler Vorhang, der mit der Wartezeit nach oben verschwindet
var _seconds := Label.new()
var _key := Label.new()
var _slot: int


func setup(player: Player, slot: int) -> void:
	_player = player
	_slot = slot
	_id = player.hero.ability_on(slot)
	var ability: Dictionary = player.hero.ability(_id)
	_color = Color.html(String(ability.get("color", "#ffffff")))
	custom_minimum_size = ItemSlot.SLOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme_type_variation = &"Slot"
	_glow.border_color = _color
	_glow.border_width = 3.0
	_glow.editor_only = false
	_glow.visible = false
	_icon.texture = icon_of(ability)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wait.show_percentage = false
	_wait.fill_mode = ProgressBar.FILL_TOP_TO_BOTTOM
	_wait.max_value = 1.0
	_wait.step = 0.0
	_wait.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var curtain := StyleBoxFlat.new()
	curtain.bg_color = Color(0.0, 0.0, 0.0, 0.7)
	_wait.add_theme_stylebox_override("fill", curtain)
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seconds.theme_type_variation = &"HudLabel"  # sie liegen auf dem Bild
	_seconds.add_theme_font_size_override("font_size", 22)
	_key.theme_type_variation = &"KeyCap"
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.custom_minimum_size.x = KeyText.CAP
	var corner := Control.new()  # die Kappe hängt über die Ecke hinaus, so bleibt vom Bild mehr zu sehen
	corner.add_child(_key)
	for child: Control in [_icon, _wait, _glow, _seconds, corner]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(child)
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_key.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_key.position += CORNER
	player.hero.changed.connect(_read_cost)
	_read_cost()


## Bild einer Fähigkeit; null, wenn keins genannt ist oder die Datei fehlt.
static func icon_of(ability: Dictionary) -> Texture2D:
	var path: String = "%s%s.png" % [ICON_DIR, ability.get("icon", "")]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _ready() -> void:
	Options.start(get_tree()).changed.connect(_show_key)
	_show_key()


## Auch nach dem Umlegen mitten im Spiel.
func _show_key(_settings: Dictionary = {}) -> void:
	_key.text = Controls.text_of("ability_%d" % _slot, "short")


## Nur neu rechnen, wenn sich an der Klasse etwas ändert: Verbesserungen können sie billiger machen.
func _read_cost() -> void:
	_cost = float(_player.hero.ability(_id).get("energy", 0.0))


func _process(_delta: float) -> void:
	var learned: bool = _player.hero.researched.has(_id)
	var left: float = _player.abilities.wait_left(_id)
	_icon.modulate.a = 1.0 if learned and _player.abilities.energy >= _cost else 0.25
	_key.modulate.a = 0.0 if left > 0.0 else 1.0 if learned else 0.4  # in der Wartezeit stehen dort die Sekunden
	_wait.value = _player.abilities.wait_share(_id)
	_seconds.text = "" if left <= 0.0 else str(ceili(left))
	_glow.visible = _player.buffs.has(_id)
