#!/usr/bin/env python3
"""Wertet Läufe von profil.gd aus: Millisekunden je Spielschritt und Funktion, die teuersten zuerst.

profil.py <lauf.log>             die Tabelle eines Laufs
profil.py <lauf.log> <alt.log>   was sich gegen einen zweiten Lauf geändert hat, das Größte zuerst
(lauf.log liegt bei den Bildern des Laufs. "selbst" = ohne die Funktionen, die sie ruft.)
"""
import re
import sys


def lesen(pfad):
    zeilen = open(pfad, encoding="utf-8", errors="replace").read().split("\n")
    schritte = int(next(m.group(1) for z in zeilen if (m := re.match(r"\* (\d+) Schritte", z))))
    # Der Profiler druckt jede Sekunde eine Liste und am Ende die aufsummierte: Nur die letzte zählt.
    anfang = max(i for i, z in enumerate(zeilen) if z.startswith("0:res://"))
    werte = {}
    for kopf, zahlen in zip(zeilen[anfang:], zeilen[anfang + 1:]):
        name = re.match(r"\d+:res://(.*)$", kopf)
        zahl = re.match(r"\s*total: ([\d.e-]+)/.*self: ([\d.e-]+)/.*tcalls: (\d+)", zahlen)
        if name and zahl and not name.group(1).startswith("_schau/"):  # das Drehbuch selbst wartet nur
            schluessel = re.sub(r"::\d+::", "::", name.group(1))
            neu = (float(zahl.group(1)) * 1000, float(zahl.group(2)) * 1000, int(zahl.group(3)))
            werte[schluessel] = tuple(a + b / schritte for a, b in zip(werte.get(schluessel, (0, 0, 0)), neu))
    return werte


jetzt = lesen(sys.argv[1])
vorher = lesen(sys.argv[2]) if len(sys.argv) > 2 else {}
NICHTS = (0.0, 0.0, 0.0)
print("alle zusammen %.2f ms je Schritt" % sum(w[1] for w in jetzt.values())
      + (", vorher %.2f" % sum(w[1] for w in vorher.values()) if vorher else ""))
for name in sorted(set(jetzt) | set(vorher), key=lambda n: -abs(jetzt.get(n, NICHTS)[0] - vorher.get(n, NICHTS)[0]))[:40]:
    a, b = vorher.get(name, NICHTS), jetzt.get(name, NICHTS)
    if vorher:
        print("%+7.3f  gesamt %6.3f -> %6.3f  Aufrufe %7.2f -> %7.2f  %s" % (b[0] - a[0], a[0], b[0], a[2], b[2], name))
    else:
        print("gesamt %7.3f  selbst %7.3f  Aufrufe %8.2f  %s" % (*b, name))
