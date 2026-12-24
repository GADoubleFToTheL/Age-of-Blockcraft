---
name: spielgrafik
description: Handwerk für mit Python gemalte Spielgrafik und ihr Urteil – Helligkeitsplan, Farbtreppen, Licht, Material, Figuren, Bewegung, Messlatte 1 bis 10, Nachbessern. Beim Malen, Umfärben oder Beurteilen von Bildern aus dem Spiel. Nicht für Godot-Code, Partikel oder Ton.
---

# Spielgrafik: malen, beurteilen, nachbessern

## So gilt das bei uns
- Gemalt wird mit Python und `tools/malen/malkasten.py`, der Stil steht in `tools/malen/STIL.md`. Widerspricht etwas hier dem Stil
  oder den Regeln in `.claude/agents/`, gelten Stil und Regeln.
- Die Texte unten stammen aus einem fremden Projekt und sind englisch. Zahlen mit *house* oder *start* sind Startwerte der Verfasser,
  nicht gemessen und nicht für unser Spiel geeicht.
- Verglichen wird mit dem Vorher-Bild und mit unserem eigenen besten Bild derselben Art, nie mit Bildern fremder Spiele.
- Bilder aus dem Spiel macht `tools/schauen.sh`. Kantenglättung ist SMAA (MSAA zeichnet helle Linien an jede Blockkante).
- Beim eigenen Malen gelten die mindestens fünf Runden aus `spielgrafiker.md`. Nach einem fremden Urteil höchstens **drei Runden Nachbessern**. Was dann noch stört, kommt mit Bild und Stelle in den Bericht.

| Lage | Datei |
|---|---|
| Etwas malen oder umfärben: Helligkeit, Farbe, Licht, Material, Linien, Figuren, Bewegung, Fenster | [references/code-art-craft.md](references/code-art-craft.md), nur den passenden Abschnitt |
| Himmel, Nebel, Licht und Farbstimmung der Welt | [references/code-art-recipes.md](references/code-art-recipes.md) |
| Ein Bild oder zwei Fassungen beurteilen | [references/rubric.md](references/rubric.md) |
| Ein Mangel kommt immer wieder | [references/repair-recipes.md](references/repair-recipes.md) |

## Beim Malen: das Wichtigste
1. **Erst die Helligkeit, dann die Farbe.** In Graustufen und auf 1/16 verkleinert muss man noch erkennen, worum es geht. Eine
   Helligkeitsgruppe überwiegt, die wichtigste Stelle hat den stärksten Kontrast.
2. **Farbtreppe**: drei bis vier Stufen je Material, Metall fünf bis sieben (volle Treppe: tiefer Schatten, Schatten, Grund, Licht, Glanz). Je Stufe rund 0,1 Helligkeit und fest 8 bis 20 Grad
   Farbton zum Licht oder zum Schatten hin. Der Glanz verliert 30 bis 50 % Buntheit. Fertige Funktion `farbtreppe()` in craft §3.
3. **Licht wirklich malen**: Licht, Kernschatten, Bodenkontakt. Schon diese drei machen aus einem Aufkleber einen Gegenstand.
   Schatten sind gefärbt und multipliziert, nie durchsichtiges Schwarz.
4. **Das Material steckt im Glanzlicht**: Metall mit harten Bändern und dunklen Spiegelungen, Stein breit und weich, Holz entlang der
   Maserung, Stoff fast keines.
5. **Wiederholung brechen**: jedes Brett, jeder Stein leicht anders in Ton, Größe, Drehung, dazu ein, zwei Ausnahmen. In Block-Bildern
   muss alles, was den Rand berührt, trotzdem nahtlos bleiben.
6. **Linien haben Rang**: Umriss am dicksten, innen dünner, in der tiefen Stufe der eigenen Farbtreppe statt in einem Schwarz für alles.
7. **Figuren am schwarzen Umriss unterscheidbar**, nicht nur an der Farbe. Hals, Hände und Füße gehören dazu.
8. **Ruhe ist nicht Leere**: viele Einzelheiten nur an der wichtigen Stelle, sonst große Formen und leises Material.
9. **Nacht ist kein dunkler Schleier.** Das Umgebungslicht wird schwächer und farbig, Lampen bleiben hell und warm.

## Beim Beurteilen: das Wichtigste
1. Seitenrichtig vergleichen: gleicher Blick, gleicher Ausschnitt, neutrale Namen, zufällige Reihenfolge.
2. Jedes Bild als Daumenbild, in voller Größe, in Ausschnitten, in Graustufen, stark verkleinert, stark verwischt und gespiegelt ansehen.
3. Es zählt die schwächste Stelle: Die Note ist die höchste Stufe, von der **jeder** Punkt in **jedem** Bild erfüllt ist. Den ersten
   nicht erfüllten Punkt mit Bild und Stelle aufschreiben.
4. **muss** ist, was ein Käufer in drei Sekunden bei normaler Größe bemerkt. Alles andere ist höchstens **soll**.
5. Zwei Urteile: Es gilt die niedrigere Note, bis das Gegenteil am Bild gezeigt ist.

So passen die Dimensionen aus `rubric.md` zur Messlatte des bildkritikers:

| Unsere Messlatte | Abschnitt in rubric.md |
|---|---|
| Lesbarkeit | 2.6, 2.1 |
| Farben und Licht | 2.3, 2.7 |
| Formen | 2.1 |
| Einheit des Stils | 2.9, 2.8 |
| Ruhe statt Gewusel | 2.6 |
| Handwerk | 2.2 und Abschnitt 3 |
| Eigenständigkeit | 2.9 |
| Lust, da hineinzugehen | 2.10, 2.3 |

Bewegung (2.4) und Effekte (2.5) nur benoten, wenn eine Bildfolge vorliegt, sonst „ungeprüft“.

## Nachbessern
1. Das Schlimmste zuerst, je Runde wenige Mängel, an der Quelle (Skript, Farbtreppe, Modell) statt am fertigen Bild.
2. Danach dieselben Blicke noch einmal, neben das Vorher-Bild und das eigene beste Bild gelegt.
3. War das Vorher-Bild besser, kommt es zurück.
