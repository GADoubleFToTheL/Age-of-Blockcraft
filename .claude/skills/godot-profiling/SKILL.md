---
name: godot-profiling
description: "Tempo in Godot messen und vorher gegen nachher vergleichen, ohne auf Rauschen hereinzufallen: Zeit je Bild, Performance-Monitore, einzelne Funktionen stoppen. Nur Prozessorzeit. Nicht für Grafikkarten-Tempo und nicht für die Frage, ob etwas richtig läuft (godot-verify)."
---

# godot-profiling — numbers before and after

A change is faster when two runs of the same moment say so, not when a frame counter looks better
once. Sample a window of frames with the same clock, several windows per side, and compare against
the noise the windows themselves show.

## So gilt das bei uns
- **Bildrate mit vielen Leuten:** `tools/messen/tempo.gd` misst das schon (80, 140, 200 Einheiten), gestartet über `tools/schauen.sh` mit `EXTRA="--headless --max-fps 60"`. Dafür keinen neuen Messaufbau bauen.
- **Vergleichen:** `scripts/compare_runs.py` liest nur Messfenster im Format `perf-window/1` (JSON, wie sie `resources/perf_sampler.gd` schreibt). `tempo.gd` druckt Textzeilen. Dessen Zahlen mehrerer Läufe entweder von Hand nebeneinanderstellen (mindestens drei je Seite, die Streuung nennen) oder als solche Fenster ablegen, Pflichtfelder in `reference/method.md` §4.
- Hier gibt es keine Grafikkarte: Es zählt nur **Prozessorzeit**. Aussagen über Licht, Schatten, Shader oder Kantenglättung gibt keine dieser Zahlen her.
- `GODOT_BIN=/opt/godot/godot`, dazu `XDG_DATA_HOME=$(mktemp -d)`, damit echte Spielstände draußen bleiben. Auf dem Rechner läuft während der Messung nichts anderes.
- `perf_run.py` wertet jede `ERROR:`-Zeile als FAIL. Bei `res://scenes/world.tscn` können das Meldungen des Zeichners ohne Bildschirm sein (`rendering/dummy`), die `tools/pruefen.sh` ausnimmt.

## Load what the situation needs

| The situation | Read |
|---|---|
| "Is it faster now?"; a before and after table for a change | the method below, then `reference/method.md` |
| What `TIME_PROCESS`, `TIME_FPS`, the object and render monitors mean; why a monitor reads 0 | `reference/monitors.md` |
| A game number on the monitor list (parcels in play, sentries awake) | `reference/monitors.md` → "Custom monitors" |
| `--benchmark-file`, `--print-fps`, `--profiling` | `reference/monitors.md` → "Command-line options" |
| Timing one function | `reference/method.md` → "Time one function" |
| Frame cost at a moment deep in play | `reference/method.md` → "Deep in play" |
| Is the change correct, not just fast | `godot-verify` |

## The method

1. Pass the sampler by its absolute path (`--sampler "$PWD/resources/perf_sampler.gd"` from this folder); nothing is copied into the project.
2. Sample the same scene before and after the change, three windows each:

```bash
python3 scripts/perf_run.py --project /home/user/Age-of-Blockcraft --sampler "$PWD/resources/perf_sampler.gd" --scene res://scenes/world.tscn --out /tmp/perf/before.json --repeat 3
python3 scripts/perf_run.py --project /home/user/Age-of-Blockcraft --sampler "$PWD/resources/perf_sampler.gd" --scene res://scenes/world.tscn --out /tmp/perf/after.json --repeat 3
python3 scripts/compare_runs.py --before /tmp/perf/before-1.json /tmp/perf/before-2.json /tmp/perf/before-3.json \
    --after /tmp/perf/after-1.json /tmp/perf/after-2.json /tmp/perf/after-3.json --max-regress frame_usec:10
```

3. Report the sentence with numbers, the table, and what the run could not measure.

`perf_run.py` runs `godot --headless -l en --path . --fixed-fps 60 --quit-after N -s
res://perf/perf_sampler.gd -- --scene=... --warmup=120 --frames=600 --out=...` under a wall-clock
timeout. It passes when every run prints `PERF_DONE` with no marker line and exit 0; it fails on a
marker, `PERF_ERROR`, or a crash, including a crash after `PERF_DONE`; no binary, a timeout or no
sentinel is `UNVERIFIED` (3).

## What a headless window measures

| Number | Means |
|---|---|
| `frame_usec` (the sampler's own) | wall time between process frames; under `--fixed-fps` the loop is not throttled, so this is the CPU cost of a frame. The number to compare |
| object, node, orphan and resource counts | exact every frame, the same on any machine: the deterministic regression check |
| `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`, `TIME_FPS` | refreshed once per wall-clock second; `TIME_PROCESS` is the slowest frame of that second. A 600-frame fixed-step window lasts well under a second, so they still read 0.0 and 1.0 |
| render monitors | 0: the dummy renderer draws nothing |
| `custom:<id>` | every custom monitor the scene registered |

Headless is CPU only. GPU time, draw calls and video memory need a windowed run on a desktop
session, which we do not have.

## compare_runs.py

| Rule | Holds when |
|---|---|
| `--max-regress MON:PCT` | after is at most PCT% above before, or above it only within the noise (printed as a `NOTE`) |
| `--expect-drop MON:PCT` | after is at least PCT% below before and the drop is larger than the noise; needs two or more windows per side |
| `--budget MON:VALUE` | every after window's p95 is at most VALUE |

Each window gives one number per monitor (the median of its frames by default); each side is the
median of its windows; the noise is the larger side's spread. Windows of different scenes, frame
counts, warm-ups, displays or fixed steps are refused, and so is a `time_*` rule from a window
shorter than 2 s of wall time. Exit 0 every rule held, 2 a rule broke or a named monitor is
missing, 3 a file is unreadable, 1 usage or refused input.

## Discipline

- **One clock per comparison.** `frame_usec` under `--fixed-fps` for CPU work; never a real-time
  headless run, where frames wait on the loop and the number measures pacing.
- **Warm up.** The first frames pay for loading and first allocations; `--warmup` (default 120)
  keeps them out of the window.
- **Several windows, the same machine, nothing else heavy running.** One window per side cannot
  separate a change from noise, and `--expect-drop` refuses it.
- **Counts before times.** A node count that grew is a fact on every machine; a time that grew 4%
  may be the room getting warmer.
- **Remove custom monitors in `_exit_tree()`.** A lambda left registered crashes the engine at quit
  after the run has printed its sentinel, sometimes with no marker line; only the exit code shows
  it.
- **Say what was not measured.** A headless table says nothing about the GPU.
