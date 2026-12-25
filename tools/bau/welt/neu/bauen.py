"""Schreibt die fertigen Einträge für data/blocks.json, items.json und recipes.json (Bauauftrag 7.2 bis 7.4) und prüft sie gegen die Daten des Spiels.
python3 bauen.py <Ordner data/ des Spiels>"""
import json, os, sys
hier = os.path.dirname(os.path.abspath(__file__)); data = sys.argv[1]
alt = {n: json.load(open(f"{data}/{n}.json", encoding="utf-8")) for n in ("blocks", "items", "recipes", "techs", "sounds")}
seiten = lambda oben, seite, unten: {"top": oben, "side": seite, "bottom": unten}
def block(name, haerte, gibt, farbe, ton=None, bild=None, werkzeug=None, stufe=0, **mehr):
    b = {"name": name, "age": 1, "hardness": haerte, "required_tool": "none"}
    if werkzeug: b |= {"tool": werkzeug, "tool_level": stufe}
    b |= {"drop": {"item": gibt, "amount": 1} if gibt else None} | mehr | {"color": farbe}
    if bild: b["texture"] = bild
    if ton: b["sound"] = ton
    return b
B = {}  # Reihenfolge = Nummer im Gelände, nie umsortieren
B["sand"] = block("Sand", 0.5, "sand", "#dcc58f", "sand", "sand", "shovel")
B["forest_floor"] = block("Waldboden", 0.6, "dirt", "#64683d", "earth", seiten("forest_floor_top", "forest_floor_side", "dirt"), "shovel")
B["snow"] = block("Verschneiter Fels", 2.0, "stone", "#dfe8ee", "snow", seiten("snow_top", "snow_side", "stone"), "pickaxe", 1)
B["water"] = block("Wasser", 0.0, None, "#3f8294", material="water", solid=False, height=0.85)
for k, name, farbe, bild in (("needles", "Nadeln", "#2f6550", "needles"), ("snowy_needles", "Verschneite Nadeln", "#9fb9bb", seiten("snowy_needles_top", "snowy_needles", "needles")), ("dry_leaves", "Laub", "#7f8a45", "dry_leaves"), ("light_leaves", "Laub", "#5f9440", "light_leaves")):
    B[k] = block(name, 0.2, None, farbe, "leaves", bild, plant=True)
for k, name, farbe in (("tall_grass", "Hohes Gras", "#7dab52"), ("flower_red", "Mohn", "#d2472f"), ("flower_blue", "Glockenblume", "#5a74cf"), ("flower_white", "Margerite", "#efe9da"), ("fern", "Farn", "#5d9150"), ("mushrooms", "Pilze", "#96603a"), ("dry_grass", "Dürres Gras", "#cbb06a"), ("reeds", "Schilf", "#929c5c"), ("pebbles", "Steinchen", "#9a948d")):
    B[k] = block(name, 0.05, None, farbe, "stone" if k == "pebbles" else "leaves", mesh=k, solid=False)
for k, name, haerte, werkzeug, ton, farbe, bild in (("planks", "Bretter", 1.2, "axe", "wood", "#a67c52", "planks"), ("bricks", "Ziegel", 2.0, "pickaxe", "stone", "#94483a", "bricks"), ("rubble", "Bruchstein", 2.0, "pickaxe", "stone", "#9b9384", "rubble"),
        ("half_timber", "Fachwerk", 1.5, "axe", "wood", "#c9b08a", seiten("planks", "half_timber", "planks")), ("plaster", "Lehmputz", 0.8, "pickaxe", "earth", "#dccba8", "plaster"), ("thatch", "Strohdach", 0.4, "axe", "leaves", "#b58d45", seiten("thatch_top", "thatch", "thatch")),
        ("shingles", "Holzschindeln", 1.0, "axe", "wood", "#7d5138", "shingles"), ("cobbles", "Pflaster", 2.0, "pickaxe", "stone", "#a09a90", "cobbles")):
    B[k] = block(name, haerte, k, farbe, ton, bild, werkzeug)
B["glass"] = block("Glas", 0.3, "glass", "#cfe6e4", "glass", material="glass")
B["lantern"] = block("Laterne", 0.1, "lantern", "#ffd08a", "glass", model="lantern", solid=False, light={"at": [0.5, 0.4, 0.5], "color": "#ffd08a", "energy": 2.4, "day": 0.33, "range": 6.5})
I = {k: {"name": B[k]["name"], "stack_size": 64, "color": B[k]["color"], "icon": f"items/{k}", "places_block": k, "research_value": 0.05 if k == "sand" else 0.0} for k in ("sand", "bricks", "rubble", "half_timber", "plaster", "thatch", "shingles", "cobbles", "glass", "lantern")}
I["straw"] = {"name": "Stroh", "stack_size": 64, "color": "#d9bb6a", "icon": "items/straw", "research_value": 0.0}
R = {}
for k, muster, key, gibt, zahl, tech in (("bricks", "CC/CC", {"C": "clay"}, "bricks", 4, 1), ("rubble", "SS/SC", {"S": "stone", "C": "clay"}, "rubble", 4, 0), ("half_timber", "PC/CP", {"P": "planks", "C": "clay"}, "half_timber", 4, 0), ("plaster", "C/D", {"C": "clay", "D": "dirt"}, "plaster", 2, 0),
        ("thatch", "SS/SS", {"S": "straw"}, "thatch", 4, 0), ("shingles", "PP/PP", {"P": "planks"}, "shingles", 4, 0), ("cobbles", "SS", {"S": "stone"}, "cobbles", 2, 0), ("glass", "SS/SS", {"S": "sand"}, "glass", 4, 1), ("glass_flint", "FF", {"F": "flint"}, "glass", 2, 1), ("lantern", "I/G/T", {"I": "iron", "G": "glass", "T": "torch"}, "lantern", 2, 0)):
    R[k] = {"pattern": muster.split("/"), "key": key, "result": {"item": gibt, "count": zahl}} | ({"requires_tech": "fire"} if tech else {})
# Prüfen
dinge = set(alt["items"]) | set(I)
assert not set(B) & set(alt["blocks"]) and not set(I) & set(alt["items"]) and not set(R) & set(alt["recipes"])
for k, b in B.items(): assert b["drop"] is None or b["drop"]["item"] in dinge, k
for k, i in I.items(): assert i.get("places_block", k) in B or k == "straw", k
flach = lambda r: ("/".join(r["pattern"]), tuple(sorted(r["key"].items())))
gefuellt = lambda r: tuple(tuple(r["key"].get(c, "") for c in z) for z in r["pattern"])
muster = {}
for k, r in {**alt["recipes"], **R}.items():
    assert all(v in dinge for v in r["key"].values()) and r["result"]["item"] in dinge, k; assert len(r["pattern"]) <= 3 and max(map(len, r["pattern"])) <= 3, k
    assert gefuellt(r) not in muster, (k, muster.get(gefuellt(r))); muster[gefuellt(r)] = k
assert "fire" in alt["techs"]
print("neue Töne:", sorted({b["sound"] for b in B.values() if "sound" in b} - {t.split("_", 1)[1] for t in alt["sounds"] if t.startswith("hit_")}))
print("neue Bilder:", sorted({n for b in B.values() if "texture" in b for n in (b["texture"].values() if isinstance(b["texture"], dict) else [b["texture"]])} - {n for b in alt["blocks"].values() if "texture" in b for n in (b["texture"].values() if isinstance(b["texture"], dict) else [b["texture"]])}))
for n, d in (("blocks", B), ("items", I), ("recipes", R)): open(f"{hier}/{n}_neu.json", "w", encoding="utf-8").write("{\n" + ",\n".join(f'\t{json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in d.items()) + "\n}\n")
print(len(B), "Blöcke,", len(I), "Gegenstände,", len(R), "Rezepte")
