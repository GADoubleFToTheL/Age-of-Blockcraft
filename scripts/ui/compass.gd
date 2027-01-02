class_name Compass
extends Control
## Kompass-Streifen oben in der Mitte: die Himmelsrichtungen und darauf ein Zeichen für alles, wohin man gehen kann, darunter die Entfernung
## in Blöcken. Was man ansieht, zeigt auch seinen Namen. Was hinter einem liegt, klebt mit einem Pfeil am Rand.
## Gezeichnet wird nur neu, wenn sich etwas bewegt hat.

const EXTENT := Vector2(540, 50)  ## die Enden laufen aus, gut zu sehen sind rund 440
const BESIDE: float = VillagePanel.WIDTH + 20.0  ## so viel bleibt links für die Dorf-Tafel frei und rechts genauso viel
const VIEW: float = PI / 2.0  ## so weit nach links und rechts reicht der Streifen
const EDGE: float = 64.0  ## so weit vom Rand entfernt klebt das erste Zeichen
const SIGN: float = 28.0
const BESIDE_IT: float = SIGN + 4.0  ## so weit rückt ein Zeichen von einem wichtigeren weg …
const WITH_ARROW: float = 48.0  ## … und so weit am Rand: Dazwischen passt sein Pfeil
const MIDDLE: float = 26.0  ## so nah an der Mitte sieht man etwas an
const FLAG: Texture2D = preload("res://assets/ui/flag.png")
const CLOTH: Texture2D = preload("res://assets/ui/flag_cloth.png")
const CHECK: Texture2D = preload("res://assets/ui/check.png")
const ARROW: Texture2D = preload("res://assets/ui/arrow.png")
const NEEDLE: Texture2D = preload("res://assets/ui/needle.png")  ## hier schaut man hin

## Was der Streifen zeigt, das Wichtigste zuerst, je {"name", "at": Vector3, "picture": Texture2D, "cloth": Color einer Fahne, "done": Haken}
var marks: Array[Dictionary] = []
var _seen: Array = []  ## was gerade gezeichnet ist (_places): Bleibt es gleich, bleibt das Bild
var _from: Vector3
var _forward := Vector3.FORWARD


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view: float = get_viewport_rect().size.x
	size = Vector2(minf(EXTENT.x, view - 2.0 * BESIDE), EXTENT.y)
	position = Vector2(roundf((view - size.x) / 2.0), 12.0)
	_seen.clear()


func show_from(from: Vector3, forward: Vector3) -> void:
	_from = from
	_forward = forward
	var seen: Array = [snappedf(turn(Vector3.FORWARD), 0.001)]
	for mark: Dictionary in marks:
		seen.append_array([mark["name"], mark.get("done", false), snappedf(turn(mark["at"] - from), 0.001), distance(mark)])
	if seen != _seen:
		_seen = seen
		queue_redraw()


## Winkel vom Blick zu dieser Richtung, −PI bis PI: rechts ist größer als null.
func turn(offset: Vector3) -> float:
	return Vector2(_forward.x, _forward.z).angle_to(Vector2(offset.x, offset.z))


func distance(mark: Dictionary) -> int:
	return roundi(Vector2(mark["at"].x - _from.x, mark["at"].z - _from.z).length())


## Wo jedes Zeichen steht: {"mark", "x": Mitte, "side": −1, 0 oder 1 (links oder rechts am Rand mit Pfeil), "named": mit Namen}. Benannt ist
## höchstens eines, das wichtigste in der Mitte. Kommen sich zwei zu nahe, rückt das weniger wichtige zur Seite.
func places() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var named: bool = false
	for mark: Dictionary in marks:
		var angle: float = turn(mark["at"] - _from)
		var side: int = 0 if absf(angle) <= VIEW else signi(roundi(signf(angle)))
		var x: float = _x_of(side * VIEW if side != 0 else angle)
		var is_named: bool = not named and side == 0 and absf(x - size.x / 2.0) <= MIDDLE
		named = named or is_named
		result.append({"mark": mark, "x": _free_place(x, side, result), "side": side, "named": is_named})
	return result


## Nächster freie Platz neben den Zeichen, die schon stehen. Am Rand geht es nur nach innen.
func _free_place(x: float, side: int, taken: Array[Dictionary]) -> float:
	var room: float = BESIDE_IT if side == 0 else WITH_ARROW
	var way: float = -side
	while true:
		# ein Hauch weniger als room: Sonst hielte ein Rundungsfehler den neuen Platz für besetzt, und die Suche endete nie
		var near: Array[Dictionary] = taken.filter(func(place: Dictionary) -> bool: return absf(place["x"] - x) < room - 0.1)
		if near.is_empty():
			break
		if way == 0.0:
			way = 1.0 if x >= near[0]["x"] else -1.0
			if absf(near[0]["x"] + way * room - size.x / 2.0) > size.x / 2.0 - EDGE:
				way = -way
		x = near[0]["x"] + way * room
	return x


## Läge ein Buchstabe bei x unter diesem Zeichen? Am Rand gehört sein Pfeil dazu.
static func covers(place: Dictionary, x: float) -> bool:
	return absf(place["x"] + place["side"] * 8.0 - x) < 24.0 + absf(place["side"]) * 8.0


func _x_of(angle: float) -> float:
	return size.x / 2.0 + angle / VIEW * (size.x / 2.0 - EDGE)


func _draw() -> void:
	draw_style_box(get_theme_stylebox(&"panel", &"HintBand"), Rect2(Vector2.ZERO, size))
	var all: Array[Dictionary] = places()
	var letters: PackedStringArray = GameData.say("N O S W").split(" ")
	for i: int in 24:  # ein Strich je 15 Grad, bei den Himmelsrichtungen länger und mit Buchstabe
		var x: float = _x_of(turn(Vector3.FORWARD.rotated(Vector3.UP, -i * PI / 12.0)))
		var fade: float = clampf((size.x / 2.0 - absf(x - size.x / 2.0)) / 40.0, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var color := Color(WindowFrame.QUIET, fade * (0.9 if i % 6 == 0 else 0.55))
		draw_rect(Rect2(x - 1.0, 5.0, 2.0, 7.0 if i % 6 == 0 else 4.0), color)
		if i % 6 == 0 and not all.any(func(place: Dictionary) -> bool: return covers(place, x)):
			_write(letters[i / 6], Vector2(x, 27.0), &"ColumnLabel", 18, Color(WindowFrame.TEXT, fade))
	var taken: Array[Vector2] = []  # von wo bis wo unten schon etwas steht; wer später kommt, lässt seine Zahl weg
	for place: Dictionary in all:
		var text: String = str(distance(place["mark"])) if not place["named"] else "%s  %d" % [place["mark"]["name"], distance(place["mark"])]
		var style: StringName = &"TileLabel" if place["named"] else &"TileNote"
		var half: float = _width_of(text, style, 14 if place["named"] else 13) / 2.0
		var x: float = clampf(place["x"], half + 12.0, size.x - half - 12.0)
		if not taken.any(func(other: Vector2) -> bool: return x + half + 6.0 > other.x and x - half - 6.0 < other.y):
			taken.append(Vector2(x - half, x + half))
			_write(text, Vector2(x, 45.0), style, 14 if place["named"] else 13, WindowFrame.TEXT)
	draw_texture_rect(NEEDLE, Rect2(size.x / 2.0 - 8.0, -7.0, 16.0, 12.0), false)
	all.reverse()  # das Wichtigste liegt obenauf
	for place: Dictionary in all:
		_draw_sign(place)


func _draw_sign(place: Dictionary) -> void:
	var mark: Dictionary = place["mark"]
	var at := Vector2(place["x"] - SIGN / 2.0, 5.0)
	draw_texture_rect(mark["picture"], Rect2(at, Vector2(SIGN, SIGN)), false)
	if mark.has("cloth"):
		var flag: Rect2 = Rect2(at, Vector2(SIGN, 30)) if mark["picture"] == FLAG else Rect2(at + Vector2(13, 10), Vector2(17, 18))
		if mark["picture"] != FLAG:
			draw_texture_rect(FLAG, flag, false)
		draw_texture_rect(CLOTH, flag, false, mark["cloth"])
	if mark.get("done", false):
		draw_texture_rect(CHECK, Rect2(at + Vector2(14, 14), Vector2(16, 16)), false)
	if place["side"] != 0:
		draw_texture_rect(ARROW, Rect2(place["x"] + place["side"] * 22.0 - 8.0, 11.0, 16.0 * place["side"], 16.0), false, WindowFrame.TEXT)


## Zeile, deren Mitte unten bei at liegt.
func _write(text: String, at: Vector2, style: StringName, font_size: int, color: Color) -> void:
	draw_string(get_theme_font(&"font", style), at - Vector2(_width_of(text, style, font_size) / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _width_of(text: String, style: StringName, font_size: int) -> float:
	return get_theme_font(&"font", style).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
