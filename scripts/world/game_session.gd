class_name GameSession
extends RefCounted
## Was der Startbildschirm der Welt mitgibt: Speicherplatz, Spielmodus, Schwierigkeitsgrad, Klasse der Figur, neu oder laden.
## Statisch statt Autoload: die Welt startet auch allein (Tests, Prüfläufe) – dann gilt Platz 0 = es wird nichts gespeichert.

const DEFAULT_DIFFICULTY: String = "medium"  ## gilt für Spielstände von früher und in der friedlichen Welt
const DEFAULT_NATION: String = "boar"  ## wohnt in jeder Welt von früher, und mit seinen Zahlen rechnet der Startbildschirm

static var slot: int = 0  ## 1–3; 0 = kein Speicherplatz
static var mode_id: String = "normal"  ## id aus data/modes.json
static var difficulty_id: String = DEFAULT_DIFFICULTY  ## id aus data/difficulties.json; beim Laden gilt die aus dem Spielstand
static var class_id: String = ""  ## id aus data/classes.json; "" = ohne Klasse
static var load_save: bool = false  ## true = den Spielstand des Platzes laden
static var next: Dictionary = {}  ## „Noch eine Partie“ mit diesem "mode" und "difficulty": Der Startbildschirm fragt gleich nach der Klasse; {} = nein
static var nation: String = DEFAULT_NATION  ## das Gegner-Volk, id aus "nations" in data/ai.json. Die Welt trägt es hier ein: Ihre Zahl entscheidet
static var world_seed: int = 0  ## Zahl der Welt (LandGenerator); 0 = die Welt von früher. Beim Laden gilt die aus dem Spielstand, und die Welt trägt sie hier ein
