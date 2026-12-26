class_name Equipment
extends RefCounted
## Wirkung von Werkzeug, Waffe und Rüstung: Grundwirkung aus items.json ("equipment") plus Verzauberungen
## (im Feld unter "enchantments" als {id: Stufe}, Werte aus enchantments.json).

const SLOT_NAMES: Dictionary = {"tool": "Werkzeug", "weapon": "Waffe", "armor": "Rüstung"}


## "tool", "weapon", "armor" oder "" (keine Ausrüstung).
static func slot_type(item_id: String, items: Dictionary) -> String:
	return String(items.get(item_id, {}).get("equipment", {}).get("slot", ""))


## Wie oft dieses Stück neu benutzt werden kann ("durability" in items.json); 0 = hält ewig (z. B. Rüstung, Rohstoffe).
static func durability_of(slot: Dictionary, items: Dictionary) -> int:
	return 0 if slot.is_empty() else int(items.get(slot["item"], {}).get("equipment", {}).get("durability", 0))


## Schuss-Werte des Stücks in der Hand ("ranged" in items.json: Munition, Schaden, Pause, Dauerfeuer, Reichweite …);
## {} = keine Schusswaffe.
static func ranged_of(slot: Dictionary, items: Dictionary) -> Dictionary:
	return {} if slot.is_empty() else items.get(slot["item"], {}).get("equipment", {}).get("ranged", {})


## Alle Werte-Änderungen eines Feldes ({"stat", "op", "value"}).
static func effects_of(slot: Dictionary, items: Dictionary, enchantments: Dictionary) -> Array:
	if slot.is_empty():
		return []
	var result: Array = []
	result.append_array(items.get(slot["item"], {}).get("equipment", {}).get("effects", []))
	var on_item: Dictionary = slot.get("enchantments", {})
	for id: String in on_item:
		var levels: Array = enchantments.get(id, {}).get("levels", [])
		var level: int = int(on_item[id])
		if level >= 1 and level <= levels.size():
			result.append_array((levels[level - 1] as Dictionary).get("effects", []))  # jede Stufe ersetzt die vorige
	return result


## Passt das gehaltene Stück als Werkzeug zu diesem Block? Die Art muss stimmen ("tool" in blocks.json und
## bei "equipment" in items.json, z. B. "pickaxe" für Stein). Nur dann beschleunigt es den Abbau.
static func tool_fits(held: Dictionary, block: Dictionary, items: Dictionary) -> bool:
	var kind: String = String(block.get("tool", ""))
	return not kind.is_empty() and not held.is_empty() \
		and String(items.get(held["item"], {}).get("equipment", {}).get("tool", "")) == kind


## Gibt der Block mit diesem Stück in der Hand etwas her? Blöcke mit "tool_level" ab 1 brauchen die passende
## Werkzeug-Art mindestens in dieser Stufe ("level" in items.json); alle anderen gehen auch mit der Hand.
static func can_harvest(held: Dictionary, block: Dictionary, items: Dictionary) -> bool:
	var needed: int = int(block.get("tool_level", 0))
	return needed <= 0 or (tool_fits(held, block, items)
		and int(items[held["item"]]["equipment"].get("level", 0)) >= needed)


## Name des einfachsten Werkzeugs, mit dem dieser Block etwas hergibt, z. B. „Holz-Spitzhacke“ ("" = keins bekannt).
static func needed_tool_name(block: Dictionary, items: Dictionary) -> String:
	var best: String = ""
	var best_level: int = 0
	for item_id: String in items:
		var equipment: Dictionary = items[item_id].get("equipment", {})
		var level: int = int(equipment.get("level", 0))
		if String(equipment.get("tool", "")) == String(block.get("tool", "")) and level >= int(block.get("tool_level", 0)) \
				and (best.is_empty() or level < best_level):
			best = String(items[item_id].get("name", item_id))
			best_level = level
	return best


## Was die Figur gerade trägt: das gewählte Feld der Schnellleiste (nur Werkzeug oder Waffe) und das Rüstungsfeld.
## with_held = false lässt das Gehaltene weg (beim Abbau mit dem falschen Werkzeug zählt nur die bloße Hand).
static func worn_effects(inventory: Inventory, items: Dictionary, enchantments: Dictionary, with_held: bool = true) -> Array:
	var result: Array = []
	var held: Dictionary = inventory.get_selected()
	if with_held and not held.is_empty() and slot_type(held["item"], items) in ["tool", "weapon"]:
		result.append_array(effects_of(held, items, enchantments))
	result.append_array(effects_of(inventory.armor, items, enchantments))
	return result


## Wert der Figur: erst die Ausrüstung, dann die Forschung des Dorfes. Andersherum träfen „20 % mehr Schaden“ nur die bloße Faust.
static func player_stat(stat_name: String, base: float, village: Village, inventory: Inventory,
		items: Dictionary, enchantments: Dictionary, with_held: bool = true) -> float:
	var value: float = base if inventory == null else Research.apply_effects(worn_effects(inventory, items, enchantments, with_held), stat_name, base)
	return value if village == null else village.stat(stat_name, value)
