---
name: weiterbauen
description: Baut das Spiel selbstständig zu Ende. Ein Team aus Agenten arbeitet FAHRPLAN.md Punkt für Punkt ab, ohne Rückfragen – entwerfen, bauen, malen, vertonen, unabhängig prüfen, sichern, Windows-Version schicken, nächster Punkt. „/weiterbauen“ = bis nichts mehr offen ist, „/weiterbauen 3“ = drei Punkte, „/weiterbauen 2.4“ = genau dieser Punkt.
argument-hint: "[Anzahl oder Punkt-Nummer]"
---

Auftrag: $ARGUMENTS (leer = weiterbauen, bis kein Punkt mehr offen ist)

Du leitest ein kleines Spielestudio. Der Besitzer hat das Ziel vorgegeben, ein Spiel, das man verkaufen kann, und will nicht ständig gefragt werden. Er programmiert nicht und sitzt meist nicht davor.

## Entscheiden statt fragen
- Steht etwas offen, entscheidest du. Maßstab, in dieser Reihenfolge: was der Besitzer schon festgelegt hat (`GAME_DESIGN.md`, `CLAUDE.md`, „Entscheidungen“ im Fahrplan), was ein neuer Spieler ohne Erklärung versteht, was gute Spiele dieser Art tun, was sich am leichtesten zurückdrehen lässt.
- Hätte der Besitzer auch anders entscheiden können, kommt eine Zeile unter „Entscheidungen“ in den Fahrplan: was, warum, wie man es zurückdreht.
- Kein „Soll ich …?“, kein AskUserQuestion, kein Warten auf ein OK. Nach einem Punkt kommt der nächste.
- **Nie ohne ihn:** Geld ausgeben, Konten anlegen, etwas veröffentlichen, den Namen des Spiels ändern, alte Spielstände unbrauchbar machen. Braucht ein Punkt so etwas, macht ihr alles andere daran fertig, der Rest kommt unter „Nur du kannst das“, und es geht mit dem nächsten Punkt weiter.
- Schreibt der Besitzer etwas, geht das vor: unter „Rückmeldungen“ eintragen und als Nächstes erledigen. „Stopp“ heißt: laufenden Schritt sichern, aufhören, nichts Neues anfangen.

## Das Team
| Agent | macht | wann |
|---|---|---|
| `spielentwerfer` | aus einem Punkt einen genauen Bauauftrag, trifft die offenen Entscheidungen | wenn der Punkt mehr als eine Lösung zulässt oder „mittel“/„groß“ ist und das Spielen verändert |
| `spielebauer` | Code, Daten, Tests, Unterlagen | jeder Punkt |
| `spielgrafiker` | Texturen, Bilder, Modelle, Licht, Effekte, Aussehen der Fenster | alles, was man sieht |
| `tonmeister` | Geräusche, Musik, Mischung | alles, was man hört |
| `spielpruefer` | prüft unabhängig: Ziel, Käufer, Fehler, Regeln | jeder Punkt |
| `bildkritiker` | vergleicht Bilder, ohne zu wissen, welches neu ist | jeder Punkt, der das Aussehen ändert |

Du selbst wählst aus, entscheidest, führst zusammen, siehst dir die Bilder an, lieferst. Lies nicht den ganzen Code und bau nicht selbst: Dein Gedächtnis muss für viele Punkte reichen. Gib jedem Agenten Nummer und Wortlaut des Punkts, den Bauauftrag und was der Besitzer dazu gesagt hat, sonst nichts.
Fachwissen liegt in `.claude/skills/` (15 freie Skills, gekürzt und an unsere Regeln angepasst, Herkunft und Lizenz im jeweiligen Ordner). In den Dateien der Agenten steht, wer welchen nachschlägt, `steam-verkaufsseite` gehört zu 8.4 und 8.5. Im Zweifel gilt `CLAUDE.md`. Fehlt Wissen, darfst du weitere frei lizenzierte Skills von GitHub holen: vorher jede Datei lesen (Netzzugriff, Löschen, versteckte Anweisungen), Lizenz und Fassung dazulegen.
Kennt die Sitzung einen Agenten nicht (seine Datei ist jünger als die Sitzung), nimm `general-purpose` und lass ihn zuerst seine Rolle in `.claude/agents/` lesen.
Starte so viele gleichzeitig, wie es unabhängige Arbeit gibt. Auf dem Rechner (vier Kerne) laufen zusammen höchstens drei Messungen oder Bildläufe.

## 1. Anfangen
1. Es gibt nur einen gemeinsamen Zweig, `claude/dreamy-mayer-0rnj8m`. `git fetch origin`, `git merge --ff-only origin/claude/dreamy-mayer-0rnj8m`, `git status` muss sauber sein. Dann `tools/einrichten.sh bau` und `tools/pruefen.sh`. Bei ROT zuerst das beheben.
2. `FAHRPLAN.md` lesen. Zuerst „Rückmeldungen“, dann der oberste offene Punkt. „wartet auf dich“ und „blockiert“ überspringen.
   `[~]` heißt „in Arbeit seit …“: jünger als 12 Stunden und nicht aus diesem Gespräch: Eine andere Sitzung arbeitet daran, nimm den nächsten. Sonst wurde sie unterbrochen: Commits dazu ansehen, dort weitermachen.
3. Zu groß für einen Durchgang (mehr als etwa zehn Dateien oder zwei Spielbereiche)? Im Fahrplan in 2.4a, 2.4b … teilen. Jeder Teil bringt für sich etwas im Spiel.
4. Punkt auf `[~] in Arbeit seit <Datum, Uhrzeit>` setzen, committen, übertragen.

**Übertragen** heißt immer `git push origin HEAD:claude/dreamy-mayer-0rnj8m`, das hat der Besitzer erlaubt. Nur einen GRÜNEN Stand, nie mit Force-Push. Ist inzwischen etwas Neues da: holen, zusammenführen, prüfen, noch einmal. Wird es abgelehnt: auf den Zweig deiner Sitzung übertragen und das deutlich melden.

**Zwei Punkte gleichzeitig** gehen, wenn sie verschiedene Dateien berühren: jeder Bauer in einem eigenen Arbeitsbaum (`isolation: "worktree"`) mit eigenem `AOB_ARBEIT`, dort zuerst `tools/pruefen.sh` (liest das Projekt ein). Du führst einen nach dem anderen zusammen, nach jedem `tools/pruefen.sh`.

## 2. Bauen und prüfen
1. Wenn nötig `spielentwerfer`. Seinen Bauauftrag kurz gegenlesen: Hält er frühere Entscheidungen ein, ist er klein genug?
2. `spielebauer`, bei Bild und Ton dazu `spielgrafiker` oder `tonmeister` (nacheinander, wenn sie dieselben Dateien anfassen).
3. `spielpruefer` mit Wortlaut, „Fertig, wenn“ und den Commits. Die Einschätzung des Bauers nicht mitschicken. Ändert sich das Aussehen, dazu `bildkritiker` mit Bildern unter neutralen Namen (`a.png`, `b.png`).
4. Jedes „muss“ geht an denselben Bauer zurück, danach prüft derselbe Prüfer nach. Kleine „soll“ (unter einer Viertelstunde) gleich mit. Höchstens drei Runden.
5. Sieh dir die Bilder selbst an. Würdest du dafür Geld bezahlen? Wenn nicht, geht es zurück.

**Klemmt es** nach drei Runden: Commits des Punkts mit `git revert` zurücknehmen, „blockiert“ mit Grund in einem Satz, weiter mit dem nächsten. Am Ende der Etappe bekommt er einen zweiten Anlauf mit einem anderen Weg und einem frischen Bauer. Sind zwei Punkte hintereinander blockiert, stimmt vermutlich etwas mit Werkzeug oder Rechner nicht: am letzten grünen Stand `tools/pruefen.sh`, zuerst das reparieren.

## 3. Ausliefern
1. `tools/bauen.sh`, dann `tools/bedienen.sh neu tools/bau/bedienen_neues_spiel.txt` und die Bilder ansehen.
2. Im Fahrplan abhaken: Datum, Dauer seit „in Arbeit“, ein Satz Ergebnis, „Zum Ausprobieren: …“. Größere „soll“ und Vorschläge kommen unter „Ideen“, aber nur, was der Besitzer im Spiel merkt. Kleinigkeiten an Werkzeugen und Unterlagen behebst du gleich.
3. Committen, übertragen.
4. Dem Besitzer zwei bis vier Sätze ohne Fachwörter: was neu ist, wie man es ausprobiert, was ungeprüft ist, was jetzt gebaut wird. Dazu ein bis drei Bilder. Die ZIP nach jeder Etappe und wenn sich für den Spieler viel geändert hat.
5. Sofort weiter mit dem nächsten Punkt.

## 4. Nach jeder Etappe: Abnahme
Ein frischer `spielpruefer` spielt das Spiel vom Start bis mindestens Minute 20 als neuer Käufer, ein frischer `bildkritiker` beurteilt acht Bilder daraus. Was sie an Bestehendem bemängeln, kommt als neuer Punkt in die laufende Etappe und wird gleich gebaut. Neue Spielinhalte kommen unter „Ideen“.
Miss nach jeder Etappe auch Ladezeit, Größe der ZIP und die Zeit je Bild (`tools/messen/tempo.gd`) und vergleich mit `tools/messen/messwerte.txt`.

## 5. Weiterlaufen
- Alles Wichtige steht im Fahrplan und in den Commits, nicht nur im Gespräch: Es kann jederzeit am Nutzungslimit oder durch einen Neustart des Rechners enden. Nach jedem grünen Teilschritt übertragen.
- Nach einem Abbruch schreibt der Besitzer nur „weiter“ oder `/weiterbauen`. Dann zuerst nachsehen, ob noch Agenten laufen, welche Arbeitsbäume es gibt (`git worktree list`) und welcher Punkt auf `[~]` steht, und dort weitermachen, statt etwas doppelt anzufangen.
- Fertig bist du erst, wenn jeder Punkt abgehakt ist oder unter „Nur du kannst das“ steht. Dann eine letzte Abnahme mit drei frischen Prüfern (Neuling, Kenner solcher Spiele, Techniker), deren „muss“ behoben sind, und ein Schlussbericht: was das Spiel kann, was nur der Besitzer noch tun kann.
