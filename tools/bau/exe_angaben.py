#!/usr/bin/env python3
"""Schreibt Name, Version und Symbole des Projekts in eine gebaute Windows-Datei. Ändert nur den Abschnitt mit den Ressourcen, Länge und Aufbau der Datei bleiben gleich.

    python3 tools/bau/exe_angaben.py SPIEL.exe PROJEKTORDNER

Warum nicht Godots eigener Schalter application/modify_resources: Er lässt das Symbol 24 x 24 weg (Taskleiste bei 100 %) und gibt der
Symbolgruppe einen leeren Namen, die Engine sucht sie aber als GODOT_ICON (Godot 4.7.2, platform/windows/export/template_modifier.cpp).
Lesen und vergleichen: pruefe_exe.py.
"""
import struct, sys
from pruefe_exe import GRUPPE, ICON, SYMBOLNAME, VERSION, ico, projekt, ressourcen

ENGLISCH = 1033  # Sprache, unter der die Vorlagen ihre Ressourcen führen


def auf(d, n): return d + b"\0" * (-len(d) % n)


def knoten(name, wert=b"", kinder=(), text=True):
    """Ein Eintrag im Versionsblock: Länge, Länge des Werts (bei Text in Zeichen), Art, Name, Wert, Kinder."""
    d = auf(b"\0" * 6 + name.encode("utf-16le") + b"\0\0", 4) + wert
    for k in kinder: d = auf(d, 4) + k
    return struct.pack("<3H", len(d), len(wert) // (2 if text else 1), text) + d[6:]


def versionsblock(name, text, zahlen):
    a, b, c, e = map(int, zahlen.split(".")); fest = struct.pack("<13I", 0xFEEF04BD, 0x10000, *(a << 16 | b, c << 16 | e) * 2, 0x3F, 0, 0x40004, 1, 0, 0, 0)
    # Firma und Urheber fehlen mit Absicht: Darüber hat der Besitzer noch nicht entschieden
    texte = [knoten(k, v.encode("utf-16le") + b"\0\0") for k, v in (("FileDescription", name), ("FileVersion", zahlen), ("ProductName", name), ("ProductVersion", text))]
    return knoten("VS_VERSION_INFO", fest, [knoten("StringFileInfo", kinder=[knoten("040904b0", kinder=texte)]), knoten("VarFileInfo", kinder=[knoten("Translation", struct.pack("<2H", 0x409, 0x4B0), text=False)])], text=False)


def packen(alle, adresse):
    """Ressourcen {(Art, Name, Sprache): Bytes} als Baum aus drei Ebenen: erst alle Ordner, dann die Namen, dann die Daten."""
    baum = {}
    for (art, name, sprache), d in alle.items(): baum.setdefault(art, {}).setdefault(name, {})[sprache] = d
    ordnen = lambda o: sorted(o, key=lambda k: (isinstance(k, int), k))  # Namen stehen vor Nummern
    reihe = [baum] + [baum[a] for a in ordnen(baum)] + [baum[a][n] for a in ordnen(baum) for n in ordnen(baum[a])]; stelle = {}; o = 0
    for ordner in reihe: stelle[id(ordner)] = o; o += 16 + 8 * len(ordner)
    blaetter = [b for ordner in reihe for b in ordner.values() if isinstance(b, bytes)]; daten = o; o += 16 * len(blaetter); namen = {}; worte = b""
    for ordner in reihe:
        for k in ordner:
            if isinstance(k, str): namen[k] = o + len(worte); worte += struct.pack("<H", len(k)) + k.encode("utf-16le")
    kopf = b""; i = 0; inhalt = auf(b"\0" * o + worte, 8)
    for ordner in reihe:
        kopf += struct.pack("<12x2H", sum(isinstance(k, str) for k in ordner), sum(isinstance(k, int) for k in ordner))
        for k in ordnen(ordner):
            blatt = isinstance(ordner[k], bytes); kopf += struct.pack("<2I", namen[k] | 1 << 31 if isinstance(k, str) else k, daten + 16 * i if blatt else stelle[id(ordner[k])] | 1 << 31); i += blatt
    for b in blaetter: kopf += struct.pack("<4I", adresse + len(inhalt), len(b), 0, 0); inhalt = auf(inhalt + b, 8)
    return kopf + inhalt[len(kopf):]


def schreiben(exe, ordner):
    name, text, zahlen, symbol = projekt(ordner)
    with open(exe, "r+b") as datei:
        alle, (_, platz, adresse, _, start) = ressourcen(datei); alle = {k: d for k, d in alle.items() if k[0] not in (ICON, GRUPPE, VERSION)}; gruppe = b""
        for i, (_, (kopf, bild)) in enumerate(sorted(ico(symbol).items()), 1): alle[ICON, i, ENGLISCH] = bild; gruppe += kopf[:4] + b"\1\0" + kopf[6:] + struct.pack("<H", i)  # eine Farbebene, wie in der Vorlage
        alle[GRUPPE, SYMBOLNAME, ENGLISCH] = struct.pack("<3H", 0, 1, i) + gruppe; alle[VERSION, 1, ENGLISCH] = versionsblock(name, text, zahlen); neu = packen(alle, adresse)
        # shortcut: nur so viel Platz, wie Godots eigene Symbole belegt haben (rund 140 KB); reicht das nicht mehr, 128 und 256 stärker zusammendrücken
        if len(neu) > platz: sys.exit(f"Die Angaben brauchen {len(neu)} Bytes, in {exe} sind nur {platz} frei")
        datei.seek(start); datei.write(neu.ljust(platz, b"\0"))


if __name__ == "__main__":
    if len(sys.argv) != 3: sys.exit(__doc__)
    schreiben(*sys.argv[1:])
