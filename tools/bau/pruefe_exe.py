#!/usr/bin/env python3
"""Liest Name, Version, Beschreibung und Symbole aus einer gebauten Windows-Datei und vergleicht sie mit dem Projekt.

    python3 tools/bau/pruefe_exe.py SPIEL.exe [PROJEKTORDNER]

PROJEKTORDNER: der Ordner mit der project.godot, aus der gebaut wurde (ohne Angabe: dieses Projekt). Letzte Zeile: FERTIG oder FEHLER.
Geschrieben werden die Angaben von exe_angaben.py.
"""
import json, os, re, struct, sys

ICON, GRUPPE, VERSION = 3, 14, 16
SYMBOLNAME = "GODOT_ICON"  # unter diesem Namen sucht die Engine das Symbol ihres Fensters


def abschnitte(datei):
    """Kopf der EXE: Liste (Name, Größe im Speicher, Adresse, Größe in der Datei, Stelle in der Datei) und die Adresse der Ressourcen."""
    datei.seek(0); d = datei.read(4096); pe = struct.unpack_from("<I", d, 0x3C)[0]
    if d[:2] != b"MZ" or d[pe:pe + 4] != b"PE\0\0" or struct.unpack_from("<H", d, pe + 24)[0] != 0x20B: raise ValueError("keine 64-Bit-Windows-Datei")
    anzahl, kopf = struct.unpack_from("<H", d, pe + 6)[0], struct.unpack_from("<H", d, pe + 20)[0]; tabelle = pe + 24 + kopf
    return [(d[o:o + 8].rstrip(b"\0").decode(), *struct.unpack_from("<4I", d, o + 8)) for o in range(tabelle, tabelle + 40 * anzahl, 40)], struct.unpack_from("<I", d, pe + 24 + 112 + 16)[0]


def ressourcen(datei):
    """Alle Ressourcen {(Art, Name, Sprache): Bytes}, dazu der Abschnitt, in dem sie liegen."""
    liste, adresse = abschnitte(datei); abschnitt = next(a for a in liste if a[2] == adresse); datei.seek(abschnitt[4]); d = datei.read(abschnitt[3]); alle = {}
    def ordner(o, weg):
        for k in range(sum(struct.unpack_from("<2H", d, o + 12))):
            name, ziel = struct.unpack_from("<2I", d, o + 16 + 8 * k)
            if name >> 31: n = name & 0x7FFFFFFF; name = d[n + 2:n + 2 + 2 * struct.unpack_from("<H", d, n)[0]].decode("utf-16le")
            if ziel >> 31: ordner(ziel & 0x7FFFFFFF, (*weg, name))
            else: a, l = struct.unpack_from("<2I", d, ziel); alle[(*weg, name)] = d[a - adresse:a - adresse + l]
    ordner(0, ()); return alle, abschnitt


def angaben(d):
    """Versionsblock: alle Texte {Schlüssel: Text}, dazu die feste Dateiversion unter "fest"."""
    texte = {}
    def knoten(o):
        lang, wert, art = struct.unpack_from("<3H", d, o); k = o + 6
        while d[k:k + 2] != b"\0\0": k += 2
        name = d[o + 6:k].decode("utf-16le"); k = (k + 5) // 4 * 4  # Inhalte beginnen auf vollen 4 Bytes
        if name == "VS_VERSION_INFO": ms, ls = struct.unpack_from("<2I", d, k + 8); texte["fest"] = ".".join(str(z) for z in (ms >> 16, ms & 0xFFFF, ls >> 16, ls & 0xFFFF))
        elif art and wert: texte[name] = d[k:k + 2 * wert].decode("utf-16le").rstrip("\0")
        k = (k + wert * (2 if art else 1) + 3) // 4 * 4
        while k < o + lang: k = (k + knoten(k) + 3) // 4 * 4
        return max(lang, 6)
    knoten(0); return texte


def ico(pfad):
    """Symboldatei: {Kantenlänge: (Kopf von 12 Bytes, Bild)}."""
    d = open(pfad, "rb").read(); return {d[o] or 256: (d[o:o + 12], d[slice(*(lambda l, s: (s, s + l))(*struct.unpack_from("<2I", d, o + 8)))]) for o in range(6, 6 + 16 * struct.unpack_from("<H", d, 4)[0], 16)}


def projekt(ordner):
    """Name, voller Versionstext, Version als vier Zahlen und die Symboldatei aus project.godot."""
    t = open(os.path.join(ordner, "project.godot"), encoding="utf-8").read(); wert = lambda k: json.loads(re.search(rf'^{k}=(".*")$', t, re.M)[1])
    text = wert("config/version"); zahlen = (re.match(r"\d+(\.\d+)*", text)[0].split(".") + ["0"] * 4)[:4]
    return wert("config/name"), text, ".".join(zahlen), os.path.join(ordner, wert("config/windows_native_icon").removeprefix("res://"))


def pruefen(exe, ordner):
    name, text, zahlen, symbol = projekt(ordner); fehler = []
    def soll(was, ist, erwartet): print(f"{was}: {ist}"); ist == erwartet or fehler.append(f"{was} ist „{ist}“, erwartet „{erwartet}“")
    with open(exe, "rb") as datei:
        alle, _ = ressourcen(datei); ende = datei.seek(0, 2)
        for a in abschnitte(datei)[0]: a[3] + a[4] <= ende or fehler.append(f"Abschnitt {a[0]} reicht über das Dateiende hinaus")
        datei.seek(-12, 2); lang, marke = struct.unpack("<Q4s", datei.read(12)); start = ende - 12 - lang
        if marke == b"GDPC" and start > 0: datei.seek(start)
        soll("Spieldaten am Ende", "gefunden" if marke == b"GDPC" and start > 0 and datei.read(4) == b"GDPC" else "fehlen", "gefunden")
    v = next((angaben(d) for k, d in alle.items() if k[0] == VERSION), {})
    for was, schluessel, erwartet in (("Name", "ProductName", name), ("Beschreibung", "FileDescription", name), ("Version", "fest", zahlen), ("Dateiversion", "FileVersion", zahlen), ("Produktversion", "ProductVersion", text)): soll(was, v.get(schluessel, "fehlt"), erwartet)
    vorlage = ico(symbol); gruppe = next((d for k, d in alle.items() if k[:2] == (GRUPPE, SYMBOLNAME)), b"\0" * 6); drin = {}
    for o in range(6, 6 + 14 * struct.unpack_from("<H", gruppe, 4)[0], 14): drin[gruppe[o] or 256] = next((d for k, d in alle.items() if k[:2] == (ICON, struct.unpack_from("<H", gruppe, o + 12)[0])), b"")
    soll("Symbol in den Größen", ", ".join(map(str, sorted(drin))), ", ".join(map(str, sorted(vorlage))))
    for n, (_, bild) in vorlage.items(): drin.get(n) in (bild, None) or fehler.append(f"Symbol {n} x {n} ist ein anderes Bild als in {os.path.basename(symbol)}")
    for f in fehler: print("FEHLER:", f)
    print("FEHLER" if fehler else "FERTIG"); return not fehler


if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit(__doc__)
    try: gut = pruefen(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
    except (OSError, ValueError, IndexError, TypeError, StopIteration, struct.error) as e: print(f"FEHLER: {sys.argv[1]} ist nicht lesbar ({e or type(e).__name__})"); gut = False
    sys.exit(not gut)
