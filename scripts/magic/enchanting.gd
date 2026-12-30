class_name Enchanting
extends RefCounted
## Verzaubern am Runentisch: Werte aus data/enchantments.json. Eine neue Verzauberung belegt einen der Plätze
## des Gegenstands ("enchant_slots" in items.json), eine höhere Stufe derselben keinen weiteren.

const NUMERALS: Array[String] = ["I", "II", "III", "IV", "V"]


## Name mit Stufe, z. B. „Effizienz II“; bei nur einer Stufe ohne Zahl („Leichtfuß“).
static func level_name(enchantment: Dictionary, level: int) -> String:
	var name: String = String(enchantment.get("name", "?"))
	if enchantment.get("levels", []).size() <= 1:
		return name
	return "%s %s" % [name, NUMERALS[clampi(level, 1, NUMERALS.size()) - 1]]


## Was eine Stufe bringt, kurz genug für eine Kachel: „+20 %“ (mehr davon) oder „15 %“ (eine Chance, z. B. Glück).
## shortcut: jedes "add" gilt als Anteil; gäbe eine Verzauberung ganze Punkte dazu (z. B. 2 Leben), muss das hier unterschieden werden.
static func effect_text(step: Dictionary) -> String:
	var parts: PackedStringArray = []
	for effect: Dictionary in step.get("effects", []):
		var times: bool = effect["op"] == "mul"
		parts.append(GameData.say("%+d %%" if times else "%d %%") % roundi((float(effect["value"]) - (1.0 if times else 0.0)) * 100.0))
	return ", ".join(parts)


## Was das Stück mit dieser Stufe kann (0 = ohne sie): „240 %“ so schnell wie die bloße Hand oder „7,2“ Schaden. Forschung und Klasse kommen im
## Spiel noch dazu. figure: die Werte der bloßen Hand (player.json); wo keiner steht, ist es das Übliche, also 1 oder bei einer Chance 0.
static func value_text(slot: Dictionary, enchantment_id: String, level: int, items: Dictionary, enchantments: Dictionary, figure: Dictionary) -> String:
	var enchantment: Dictionary = enchantments[enchantment_id]
	var effect: Dictionary = enchantment["levels"][0]["effects"][0]
	var stat: String = effect["stat"]
	var bare: float = float(Equipment.ranged_of(slot, items).get(stat, figure.get(stat, 1.0 if effect["op"] == "mul" else 0.0)))
	var on_item: Dictionary = slot.get("enchantments", {}).merged({enchantment_id: level}, true)
	var value: float = Research.apply_effects(Equipment.effects_of(slot.merged({"enchantments": on_item}, true), items, enchantments), stat, bare)
	return GameData.say("%d %%") % roundi(value * 100.0) if enchantment.get("percent", false) else GameData.decimal("%.1f" % value)


## So viele Plätze für eine neue Verzauberung sind an diesem Stück noch frei.
static func free_places(slot: Dictionary, items: Dictionary) -> int:
	return int(items[slot["item"]]["equipment"].get("enchant_slots", 0)) - slot.get("enchantments", {}).size()


## Welche Stufe als Nächstes käme (1 = noch nicht verzaubert).
static func next_level(slot: Dictionary, enchantment_id: String) -> int:
	return int(slot.get("enchantments", {}).get(enchantment_id, 0)) + 1


## Warum dieses Feld (noch) nicht so verzaubert werden kann; leer = es geht. Eine Taste darin ist ein Platzhalter ({magic}), für KeyText.
static func problem(slot: Dictionary, enchantment_id: String, items: Dictionary, enchantments: Dictionary,
		village: Village, inventory: Inventory) -> String:
	if slot.is_empty():
		return "Kein Gegenstand"
	var enchantment: Dictionary = enchantments.get(enchantment_id, {})
	if not Equipment.slot_type(slot["item"], items) in enchantment.get("applies_to", []):
		return "Passt nicht zu diesem Gegenstand"
	var levels: Array = enchantment.get("levels", [])
	var level: int = next_level(slot, enchantment_id)
	if level > levels.size():
		return "Höchste Stufe erreicht"
	var taken: int = slot.get("enchantments", {}).size()
	if level == 1 and free_places(slot, items) <= 0:
		return GameData.say("Keine freien Plätze (%d von %d belegt)") % [taken, taken + free_places(slot, items)]
	var step: Dictionary = levels[level - 1]
	if village.research != null:
		var locked: String = village.research.short_problem(step)
		if not locked.is_empty():
			return locked
	return BuildMode.missing_text(village.missing(step.get("cost", {}), inventory), items)


## Bezahlt und hebt die Verzauberung des Feldes index (auch Inventory.ARMOR) um eine Stufe.
## Gibt false zurück (und zahlt nichts), wenn es nicht geht.
static func enchant(index: int, enchantment_id: String, items: Dictionary, enchantments: Dictionary,
		village: Village, inventory: Inventory) -> bool:
	var slot: Dictionary = inventory.slot_at(index)
	if not problem(slot, enchantment_id, items, enchantments, village, inventory).is_empty():
		return false
	var level: int = next_level(slot, enchantment_id)
	if not village.pay(enchantments[enchantment_id]["levels"][level - 1].get("cost", {}), inventory):
		return false
	inventory.set_enchantment(index, enchantment_id, level)
	if village.research != null:
		village.research.notice("enchant", enchantment_id, level)  # Meilensteine „Erste Verzauberung“ und „Verzauberung der Stufe III“
	return true


## Verzauberungen eines Feldes als Text, z. B. „Effizienz II, Glück I“; leer = keine.
static func summary(slot: Dictionary, enchantments: Dictionary) -> String:
	var parts: PackedStringArray = []
	var on_item: Dictionary = slot.get("enchantments", {})
	for id: String in on_item:
		parts.append(level_name(enchantments.get(id, {"name": id}), int(on_item[id])))
	return ", ".join(parts)
