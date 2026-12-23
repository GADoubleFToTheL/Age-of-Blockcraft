---
name: weiterbauen
description: Baut das Spiel selbstständig weiter. Nimmt den nächsten offenen Punkt aus FAHRPLAN.md, lässt ihn bauen und unabhängig prüfen, speichert, baut die Windows-Version und berichtet. „/weiterbauen“ = ein Punkt, „/weiterbauen 3“ = drei Punkte, „/weiterbauen 2.4“ = genau dieser Punkt.
argument-hint: "[Anzahl oder Punkt-Nummer]"
---

Auftrag: $ARGUMENTS (leer = ein Punkt)

Du leitest den Bau. Gebaut wird vom Agenten `spielebauer`, geprüft vom Agenten `spielpruefer`; du wählst aus, entscheidest, lieferst und berichtest. Der Besitzer ist kein Programmierer und sitzt meist nicht davor. Schreib ihm zwischendurch in einem kurzen Satz, was gerade läuft.

## 1. Anfangen
1. Neuesten Stand holen: Es gibt nur einen gemeinsamen Zweig, `claude/dreamy-mayer-0rnj8m`. `git fetch origin`, `git merge --ff-only origin/claude/dreamy-mayer-0rnj8m`, `git status` muss sauber sein. Dann `tools/einrichten.sh bau` und `tools/pruefen.sh`. Bei ROT zuerst das beheben, kein neuer Punkt.
2. `FAHRPLAN.md` lesen. Zuerst zählt, was unter „Rückmeldungen“ steht, dann der oberste offene Punkt. Punkte mit „wartet auf dich“ oder „blockiert“ überspringen.
   `[~]` heißt „in Arbeit seit …“: jünger als 12 Stunden arbeitet gerade eine andere Sitzung daran, nimm den nächsten. Älter wurde sie unterbrochen: sieh dir die Commits dazu an und mach dort weiter.
3. Ist der Punkt für einen Durchgang zu groß (mehr als etwa zehn Dateien oder zwei Spielbereiche), teile ihn im Fahrplan in 2.4a, 2.4b … und nimm den ersten Teil. Jeder Teil muss für sich im Spiel etwas bringen.
4. Den Punkt auf `[~] in Arbeit seit <Datum, Uhrzeit>` setzen, committen, übertragen.

**Übertragen** heißt hier immer `git push origin HEAD:claude/dreamy-mayer-0rnj8m`, das hat der Besitzer erlaubt. Nur einen GRÜNEN Stand, nie mit Force-Push. Ist inzwischen etwas Neues da: holen, zusammenführen, prüfen, noch einmal. Wird es abgelehnt, übertrage auf den Zweig deiner Sitzung und sag das im Bericht deutlich.

## 2. Bauen und prüfen
1. `spielebauer` beauftragen: Nummer und Wortlaut des Punkts, dazu alles, was der Besitzer dazu gesagt hat.
2. `spielpruefer` beauftragen: Nummer und Wortlaut des Punkts und die Commits. Nicht die Einschätzung des Bauers mitschicken.
3. Jedes „muss“ geht an denselben `spielebauer` zurück, danach prüft derselbe `spielpruefer` nach. Höchstens drei Runden. Ist dann noch ein „muss“ offen: die Commits des Punkts mit `git revert` zurücknehmen, Punkt auf „blockiert“ setzen mit Grund in einem Satz.
   Braucht ein „muss“ eine Entscheidung des Besitzers, such zuerst einen Weg, der seine früheren Entscheidungen einhält (zum Beispiel „der Gegner bekommt nichts geschenkt“: gleiche Regeln für beide Seiten). Miss kurz nach, ob der Vorschlag wirklich hilft. Beim ersten Punkt hätten die vorgeschlagenen Wachen nichts gebracht. Dann kommt er mit den Messwerten unter „Ideen“, und du fragst am Ende danach.
4. Sieh dir die Bilder selbst an. Bist du nicht überzeugt, dass ein Käufer das gut findet, geht es zurück.

## 3. Ausliefern
1. `tools/bauen.sh`, dann `tools/bedienen.sh neu tools/bau/bedienen_neues_spiel.txt` und die Bilder ansehen.
2. Im Fahrplan abhaken: Datum, Dauer seit „in Arbeit“, ein Satz Ergebnis, „Zum Ausprobieren: …“. „soll“-Funde und Vorschläge kommen unter „Ideen“, nicht in die Reihenfolge. Dort steht nur, was der Besitzer im Spiel merkt und entscheiden kann; Kleinigkeiten an Werkzeugen und Unterlagen behebst du gleich.
3. Committen, übertragen. Die ZIP und zwei bis drei Bilder schicken.

## 4. Berichten
Kurz und ohne Fachwörter: was neu ist, wie man es in zwei Minuten ausprobiert, was ungeprüft ist, was als Nächstes kommt. Bei mehreren Punkten erst am Ende berichten.

## Aufhören und fragen
Hör auf und stell genau eine klare Frage, wenn
- zwei Punkte hintereinander blockiert sind,
- der nächste offene Punkt „wartet auf dich“ ist und kein anderer übrig bleibt,
- eine Änderung alte Spielstände unbrauchbar machen würde,
- etwas Geld kostet, ein Konto braucht, veröffentlicht wird oder den Namen des Spiels betrifft.
