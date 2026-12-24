---
name: spielbalance
description: Zahlen für Einheiten, Kosten, Einkommen, Schwierigkeit und Gegner begründet festlegen und prüfen, dazu Einführung neuer Spieler. Nutzen, wenn data/units.json, buildings.json, techs.json, ages.json, ai.json oder difficulties.json geändert werden. Nicht für Programmierfehler, Aussehen oder Ton.
---

# Spielbalance

Fünf Kapitel aus einem freien Lehrtext, englisch. Erst die Zahl ausrechnen, dann im echten Spiel messen, dann ändern.

## So gilt das bei uns

- **Echtzeit statt Runden.** Die Beispiele gehen von einem rundenbasierten Handyspiel aus. Bei uns kommen dazu: **Reichweite, Laufweg und Schaden je Sekunde.** Rechne `D` als Schaden geteilt durch Pause (`damage` / `attack_cooldown`) statt je Runde. Wer weiter schießt, trifft schon, während der andere noch läuft (Reichweite geteilt durch `speed`); an engen Stellen kommen nicht alle zugleich dran. Die Preisformel `sqrt(D*H)` kennt beides nicht und ist nur der erste Anhalt.
- **Zahlen stehen in `data/*.json`,** nie im Code. Schwierigkeitsgrade ändern nur den Gegner (`data/difficulties.json`).
- **Messen im echten Spiel** mit den Fahrern in `tools/messen/`: `kampf.gd` (Probekämpfe), `dorf.gd` (Wirtschaft und Angriffe des Gegners über viele Minuten), `sturm.gd` (wie schnell ist ein neuer Spieler am Ziel). Wie man sie aufruft, steht oben in jeder Datei, frühere Werte in `tools/messen/messwerte.txt`. Vorher und nachher mit gleicher SAAT.
- **Keine Rückfragen.** Wo ein Kapitel Testspieler oder Fachleute verlangt: selbst entscheiden, unter „Entscheidungen“ im Fahrplan festhalten und ehrlich dazuschreiben, dass es kein Mensch gespielt hat.
- Auswertung laufender Online-Spiele (Kohorten, Gewinnraten vieler Spieler) haben wir nicht. Unsere Zahlen kommen aus Messläufen.
- Beispiele aus fremden Spielen erklären nur das Prinzip. Namen, Texte und Grafik daraus nie übernehmen (`CLAUDE.md`).

| Lage | Datei lesen |
|---|---|
| Einheit oder Gebäude bekommt einen Preis, eine Einheit ist zu stark, ein früher Vorsprung entscheidet alles | [kapitel/balance.md](kapitel/balance.md) |
| Rohstoffe: zu viel, zu wenig, sinnlos; neue Kosten, Umwandlung, Lager | [kapitel/wirtschaft.md](kapitel/wirtschaft.md) |
| Der Gegner wirkt dumm, unfair oder undurchschaubar; Warnungen, Absichten, Schwierigkeitsgrade | [kapitel/gegner.md](kapitel/gegner.md) |
| Aufbau der ganzen Partie: Erkunden, Ausbreiten, Zeitalter, zähes Ende, Siegbedingung | [kapitel/strategie.md](kapitel/strategie.md) |
| Die ersten Minuten, Hinweise, Hilfe an der richtigen Stelle | [kapitel/einfuehrung.md](kapitel/einfuehrung.md) |

## Ablauf

1. **Ziel aufschreiben:** Was soll ein neuer und was ein geübter Spieler erleben? Welche Ungleichheit ist gewollt?
2. **Ersten Preis rechnen:** Kapitel Balance, „Compute a first price“. Eine Zeile je Einheit, Abweichungen begründen.
3. **Vorsprung verfolgen:** Wo fängt ein Vorsprung an, sich selbst zu vergrößern, und wie lange hat der andere noch eine Wahl?
4. **Messen:** alter und neuer Stand, gleiche Saat, mehrere Läufe.
5. **Ursache ändern, nicht die Folge,** jeweils eine Zahl, dann noch einmal messen, auch die bisher schlechteste Paarung.
6. **Berichten:** Zahl vorher und nachher, Messung, was nur ein Mensch beurteilen kann.
