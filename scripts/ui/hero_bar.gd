class_name HeroBar
extends Control
## Die Figur, unten in der Mitte. Die Schnellleiste: Bretter zu je drei Feldern, mit Seil verbunden. Darüber Leben und Energie, darunter ein
## goldener Streifen für die Erfahrung. Links das Bild der Klasse mit ihrer Stufe, rechts die Fähigkeiten und die Munition.
## In der Karte ist das alles aus. Nur Leben und Energie bleiben, solange die Figur verletzt ist.

const BOARD := Vector2(164, 64)
const STEP: float = 167.0  ## von Brett zu Brett
const ON_BOARD: int = 3  ## Felder je Brett
const TOP: float = 44.0  ## so viel Platz nehmen die Balken über der Leiste ein
const EDGE: float = 8.0  ## Rahmen eines Bretts
const PITCH: float = 50.0  ## von Feld zu Feld
const CHOSEN := Rect2(-6, -10, 60, 60)  ## das gewählte Feld, von seinem gewöhnlichen Platz aus: größer und oben aus der Leiste heraus
const BAR_HEIGHT: float = 20.0
const PORTRAIT: float = 78.0

var bars := Control.new()  ## Leben, Energie, Erfahrung
var belt := Control.new()  ## Schnellleiste
var portrait := Control.new()  ## Klasse, Stufe, freie Punkte
var skills := Control.new()  ## Fähigkeiten, Munition

var _inventory: Inventory
var _items: Dictionary
var _enchantments: Dictionary
var _slots: Array[ItemSlot] = []
var _life: ProgressBar = _bar(&"LifeBar", "heart")
var _energy: ProgressBar = _bar(&"ProgressBar", "energy")
var _xp: ProgressBar = _bar(&"GoldBar")
var _level: Label  ## Stufe im Schild; wie die nächsten drei erst ab show_hero, ohne Klasse gibt es sie nicht
var _free: PanelContainer  ## freie Klassenpunkte mit der Taste zum Klassenbaum
var _free_count: Label
var _free_key: Label
var _ammo := PanelContainer.new()
var _ammo_picture: TextureRect = WindowFrame.image(null, 28.0)
var _ammo_count := Label.new()
var _hero: Hero
var _abilities: Abilities  ## der Figur; null = ohne Klasse
var _on_map: bool = false


func _init() -> void:
	for part: Control in [bars, belt, portrait, skills]:
		add_child(part)
	for bar: ProgressBar in [_life, _energy, _xp]:
		bars.add_child(bar)
	_ammo.theme_type_variation = &"HudCell"
	var pair := HBoxContainer.new()
	pair.add_child(_ammo_picture)
	pair.add_child(_ammo_count)
	_ammo.add_child(pair)
	skills.add_child(_ammo)


func setup(inventory: Inventory, items: Dictionary, enchantments: Dictionary = {}) -> void:
	_inventory = inventory
	_items = items
	_enchantments = enchantments
	var boards: int = ceili(inventory.hotbar_size / float(ON_BOARD))
	var width: float = boards * STEP - (STEP - BOARD.x)
	custom_minimum_size = Vector2(width, TOP + BOARD.y)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bars.size = Vector2(width, TOP)
	belt.position.y = TOP
	belt.size = Vector2(width, BOARD.y)
	portrait.position.x = -PORTRAIT - EDGE
	portrait.size = Vector2(PORTRAIT, TOP + BOARD.y)
	skills.position = Vector2(width + EDGE, 6)
	skills.size = Vector2(BOARD.x, TOP - 6 + BOARD.y)
	for i: int in boards:
		_board(belt, Rect2(Vector2(i * STEP, 0), BOARD))
	for i: int in boards - 1:  # das Seil liegt über dem Stoß zweier Bretter
		_put(belt, WindowFrame.image(load("res://assets/ui/tie.png"), 0.0), Rect2((i + 1) * STEP - (STEP - BOARD.x) / 2.0 - 12.0, 0, 24, 64))
	for i: int in inventory.hotbar_size:
		_slots.append(ItemSlot.new())
		belt.add_child(_slots[i])
	_arrange_bars()
	inventory.changed.connect(refresh)
	refresh()
	_let_mouse_through()


## Klasse der Figur: ihr Bild, Stufe, Erfahrung, Energie und Fähigkeiten.
func show_hero(player: Player) -> void:
	_hero = player.hero
	_abilities = player.abilities
	_arrange_bars()
	_board(portrait, Rect2(0, TOP + BOARD.y - PORTRAIT, PORTRAIT, PORTRAIT))
	_put(portrait, WindowFrame.image(ItemSlot.icon_of({"icon": _hero.info("icon", "")}), 0.0), Rect2(7, TOP + BOARD.y - PORTRAIT + 7, 64, 64))
	var shield: TextureRect = WindowFrame.image(load("res://assets/ui/shield.png"), 0.0)
	_put(portrait, shield, Rect2(52, 78, 32, 34))
	_level = Label.new()
	_level.theme_type_variation = &"BarLabel"
	_center(shield, _level)
	_free = PanelContainer.new()
	_free.theme_type_variation = &"HudCell"
	var points := HBoxContainer.new()
	points.add_theme_constant_override("separation", 3)
	_free.add_child(points)
	_free_count = Label.new()
	_free_key = Label.new()
	_free_key.theme_type_variation = &"KeyCap"
	for part: Control in [WindowFrame.image(load("res://assets/ui/bud.png"), 26.0), _free_count, _free_key]:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		points.add_child(part)
	portrait.add_child(_free)
	_board(skills, Rect2(Vector2(0, TOP - 6), BOARD))
	for i: int in Hero.ABILITY_SLOTS:
		var slot := AbilitySlot.new()
		slot.setup(player, i + 1)
		skills.add_child(slot)
		slot.position = Vector2(EDGE + i * PITCH, TOP - 6 + EDGE)
	_hero.changed.connect(_show_level)
	Options.start(get_tree()).changed.connect(func(_settings: Dictionary) -> void: _show_level())
	_show_level()
	_let_mouse_through()


func set_health(health: float, max_health: float) -> void:
	_life.max_value = max_health
	_life.value = health
	(_life.get_child(1) as Label).text = "%d/%d" % [ceili(health), roundi(max_health)]  # aufgerundet: Bei 0 lebt niemand mehr
	_show_parts()


func set_map_mode(on: bool) -> void:
	_on_map = on
	_show_parts()


func _show_parts() -> void:
	for part: Control in [belt, portrait, skills]:
		part.visible = not _on_map
	_xp.visible = not _on_map and _hero != null
	visible = not _on_map or _life.value < _life.max_value
	custom_minimum_size.y = _xp_top() if _on_map else TOP + BOARD.y


func _process(_delta: float) -> void:
	if _abilities == null:
		return
	_energy.max_value = _abilities.max_energy
	if _energy.value != _abilities.energy:
		_energy.value = _abilities.energy
		(_energy.get_child(1) as Label).text = "%d/%d" % [floori(_abilities.energy), roundi(_abilities.max_energy)]


func refresh() -> void:
	for i: int in _slots.size():
		var place := Rect2(floorf(i / float(ON_BOARD)) * STEP + i % ON_BOARD * PITCH + EDGE, EDGE, ItemSlot.SLOT_SIZE.x, ItemSlot.SLOT_SIZE.y)
		if i == _inventory.selected:
			place = Rect2(place.position + CHOSEN.position, CHOSEN.size)
		_slots[i].show_slot(_inventory.get_slot(i), _items, _enchantments)
		_slots[i].set_highlighted(i == _inventory.selected)
		_slots[i].position = place.position
		_slots[i].size = place.size
	belt.move_child(_slots[_inventory.selected], -1)  # über seinen Nachbarn und dem Rahmen
	var ammo: String = String(Equipment.ranged_of(_inventory.get_selected(), _items).get("ammo", ""))
	_ammo.visible = not ammo.is_empty()
	if _ammo.visible:
		_ammo_picture.texture = ItemSlot.icon_of(_items.get(ammo, {}))
		_ammo_count.text = str(_inventory.count(ammo))


func _show_level() -> void:
	_level.text = str(_hero.age)
	_xp.value = _hero.level_share()
	_free.visible = _hero.points >= 1.0
	_free_count.text = str(floori(_hero.points))
	_free_key.text = Controls.text_of("class_tree", "short")


## Ein Balken, sein Zeichen liegt über dem linken Ende, die Zahl steht in der Mitte.
static func _bar(style: StringName, sign_name: String = "") -> ProgressBar:
	var bar := ProgressBar.new()
	bar.theme_type_variation = style
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	if not sign_name.is_empty():
		_put(bar, WindowFrame.image(load("res://assets/ui/%s.png" % sign_name), 0.0), Rect2(-14, -4, 28, 28))
		var number := Label.new()
		number.theme_type_variation = &"BarLabel"
		_center(bar, number)
	return bar


## Leben und Energie teilen sich die Breite der Leiste; ohne Klasse gibt es nur das Leben.
func _arrange_bars() -> void:
	var width: float = custom_minimum_size.x
	_energy.visible = _abilities != null
	_xp.visible = _hero != null
	_life.position = Vector2(12, 4)
	_life.size = Vector2(width / 2.0 - 16.0 if _energy.visible else width - 12.0, BAR_HEIGHT)
	_energy.position = Vector2(width / 2.0 + 16.0, 4)
	_energy.size = Vector2(width / 2.0 - 16.0, BAR_HEIGHT)
	_xp.position = Vector2(0, _xp_top())
	_xp.size = Vector2(width, 9)


func _xp_top() -> float:
	return TOP - 14.0


static func _put(parent: Control, part: Control, place: Rect2) -> void:
	parent.add_child(part)
	part.position = place.position
	part.size = place.size


static func _board(parent: Control, place: Rect2) -> void:
	var board := Panel.new()
	board.theme_type_variation = &"HudBoard"
	_put(parent, board, place)


static func _center(parent: Control, label: Label) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Hier gibt es nichts anzuklicken: Ein Klick trifft, was in der Karte darunter liegt.
func _let_mouse_through() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in find_children("*", "Control", true, false):
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
