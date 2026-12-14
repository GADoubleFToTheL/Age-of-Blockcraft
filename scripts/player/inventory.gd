class_name Inventory
extends RefCounted
## Gegenstände der Figur. Die ersten Felder sind die Schnellleiste, danach kommt das Inventar.
## Ein Feld ist leer ({}) oder {"item": "<id aus items.json>", "count": <Anzahl>}.

signal changed

var hotbar_size: int
var selected: int = 0  ## gewähltes Feld der Schnellleiste

var _items: Dictionary
var _slots: Array[Dictionary] = []


func _init(items: Dictionary, hotbar_slots: int, inventory_slots: int) -> void:
	_items = items
	hotbar_size = hotbar_slots
	for i: int in hotbar_slots + inventory_slots:
		_slots.append({})  # jedes Feld ein eigenes leeres Dictionary, nicht alle dasselbe


func size() -> int:
	return _slots.size()


func get_slot(index: int) -> Dictionary:
	return _slots[index]


func get_selected() -> Dictionary:
	return _slots[selected]


## Wie viele Stück dieses Gegenstands noch Platz haben.
func free_space_for(item_id: String) -> int:
	var stack: int = _stack_size(item_id)
	var space: int = 0
	for slot: Dictionary in _slots:
		if slot.is_empty():
			space += stack
		elif slot["item"] == item_id:
			space += stack - int(slot["count"])
	return space


## Legt Gegenstände ab: erst auf passende Stapel, dann in leere Felder (Schnellleiste zuerst).
## Gibt zurück, wie viele nicht mehr hineingepasst haben.
func add(item_id: String, amount: int) -> int:
	var stack: int = _stack_size(item_id)
	for pass_empty: bool in [false, true]:
		for i: int in _slots.size():
			if amount <= 0:
				break
			var slot: Dictionary = _slots[i]
			if pass_empty != slot.is_empty() or (not slot.is_empty() and slot["item"] != item_id):
				continue
			var count: int = 0 if slot.is_empty() else int(slot["count"])
			var moved: int = mini(stack - count, amount)
			if moved > 0:
				_slots[i] = {"item": item_id, "count": count + moved}
				amount -= moved
	changed.emit()
	return amount


func remove_from_slot(index: int, amount: int = 1) -> void:
	var slot: Dictionary = _slots[index]
	if slot.is_empty():
		return
	var rest: int = int(slot["count"]) - amount
	_slots[index] = {} if rest <= 0 else {"item": slot["item"], "count": rest}
	changed.emit()


func swap(a: int, b: int) -> void:
	var temp: Dictionary = _slots[a]
	_slots[a] = _slots[b]
	_slots[b] = temp
	changed.emit()


func select(index: int) -> void:
	selected = posmod(index, hotbar_size)
	changed.emit()


func _stack_size(item_id: String) -> int:
	return maxi(1, int(_items.get(item_id, {}).get("stack_size", 1)))
