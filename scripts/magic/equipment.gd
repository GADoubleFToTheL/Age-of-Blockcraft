class_name Equipment
extends RefCounted
## Wirkung von Werkzeug, Waffe und Rüstung: Grundwirkung aus items.json ("equipment") plus Verzauberungen
## (im Feld unter "enchantments" als {id: Stufe}, Werte aus enchantments.json).

const SLOT_NAMES: Dictionary = {"tool": "Werkzeug", "weapon": "Waffe", "armor": "Rüstung"}


## "tool", "weapon", "armor" oder "" (keine Ausrüstung).
static func slot_type(item_id: String, items: Dictionary) -> String:
	return String(items.get(item_id, {}).get("equipment", {}).get("slot", ""))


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


## Was die Figur gerade trägt: das gewählte Feld der Schnellleiste (nur Werkzeug oder Waffe) und das Rüstungsfeld.
static func worn_effects(inventory: Inventory, items: Dictionary, enchantments: Dictionary) -> Array:
	var result: Array = []
	var held: Dictionary = inventory.get_selected()
	if not held.is_empty() and slot_type(held["item"], items) in ["tool", "weapon"]:
		result.append_array(effects_of(held, items, enchantments))
	result.append_array(effects_of(inventory.armor, items, enchantments))
	return result


## Wert der Figur: erst die Forschung des Dorfes, dann die Ausrüstung.
static func player_stat(stat_name: String, base: float, village: Village, inventory: Inventory,
		items: Dictionary, enchantments: Dictionary) -> float:
	var value: float = base if village == null else village.stat(stat_name, base)
	if inventory == null:
		return value
	return Research.apply_effects(worn_effects(inventory, items, enchantments), stat_name, value)
