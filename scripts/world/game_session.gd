class_name GameSession
extends RefCounted
## Was der Startbildschirm der Welt mitgibt: Speicherplatz, Spielmodus, Klasse der Figur, neu oder laden.
## Statisch statt Autoload: die Welt startet auch allein (Tests, Prüfläufe) – dann gilt Platz 0 = es wird nichts gespeichert.

static var slot: int = 0  ## 1–3; 0 = kein Speicherplatz
static var mode_id: String = "normal"  ## id aus data/modes.json
static var class_id: String = ""  ## id aus data/classes.json; "" = ohne Klasse
static var load_save: bool = false  ## true = den Spielstand des Platzes laden
