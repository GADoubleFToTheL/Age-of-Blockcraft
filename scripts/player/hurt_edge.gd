class_name HurtEdge
extends CanvasLayer
## Die Figur ist getroffen: Der Bildrand wird dunkelrot, die Mitte bleibt frei. Besiegt: Das Bild ist schwarz und öffnet sich am Lager weich.
## Liegt über der Welt und unter der Anzeige. Er blinkt nicht: Neue Treffer halten ihn nur.

const HOLD: float = 0.2  ## so viele Sekunden bleibt der Rand ganz da …
const FADE: float = 0.4  ## … und so lange klingt er ab
const SHORTEST: float = 0.2  ## so lange ist es mindestens schwarz: Erst nach ein, zwei Bildern meldet das Gelände, wie viel es zu zeichnen hat …
const LONGEST: float = 3.0  ## … und so lange höchstens, auch wenn ein langsamer PC dann noch zeichnet
const OPENING: float = 0.9  ## so lange öffnet sich das Schwarz
const RED := Color("#a81c14", 0.75)  ## so in den Ecken, in der Mitte der Seiten halb so stark

var _edge := TextureRect.new()
var _dark := ColorRect.new()
var _left: float = 0.0
var _waited: float = 0.0


func _ready() -> void:
	layer = 0
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	gradient.offsets = [0.42, 1.0]
	gradient.colors = [Color(RED, 0.0), RED]
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.width = 256
	picture.height = 256
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2.ONE
	_edge.texture = picture
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dark.color = Color.BLACK
	for part: Control in [_edge, _dark]:
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.visible = false
		add_child(part)


func strike() -> void:
	_left = HOLD + FADE


## Besiegt: sofort schwarz, bis wake es öffnet.
func darken() -> void:
	_left = 0.0
	_waited = 0.0
	_dark.modulate.a = 1.0
	_dark.visible = true


## Darf sich das Schwarz öffnen? drawn: Das Land am neuen Ort ist fertig gezeichnet.
func may_wake(delta: float, drawn: bool) -> bool:
	_waited += delta
	return not _dark.visible or _waited >= (SHORTEST if drawn else LONGEST)


func wake() -> void:
	if not _dark.visible:  # nach dem Laden eines Spielstands
		return
	var tween: Tween = create_tween()
	tween.tween_property(_dark, "modulate:a", 0.0, OPENING).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_dark.hide)


func _process(delta: float) -> void:
	_edge.visible = _left > 0.0
	_edge.modulate.a = minf(1.0, _left / FADE)
	_left -= delta
