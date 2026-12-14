class_name Village
extends RefCounted
## Das Dorf: gemeinsamer Vorrat, Gebäude und Dorfbewohner.

signal changed

var stock: Dictionary = {}  ## Gegenstand (id aus items.json) -> Anzahl
var buildings: Array[Node3D] = []
var units: Array[Node3D] = []
var unit_limit: int


func _init(max_units: int) -> void:
	unit_limit = max_units


func get_stock(item_id: String) -> int:
	return int(stock.get(item_id, 0))


func add_stock(item_id: String, amount: int) -> void:
	if amount <= 0:
		return
	stock[item_id] = get_stock(item_id) + amount
	changed.emit()


## Was zum Bezahlen fehlt (Gegenstand -> Anzahl), wenn Vorrat und Inventar zusammen nicht reichen.
func missing(cost: Dictionary, inventory: Inventory) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in cost:
		var lacking: int = int(cost[item_id]) - get_stock(item_id) - inventory.count(item_id)
		if lacking > 0:
			result[item_id] = lacking
	return result


## Bezahlt erst aus dem Dorf-Vorrat, den Rest aus dem Inventar der Figur. Gibt false zurück (und zahlt nichts), wenn es nicht reicht.
func pay(cost: Dictionary, inventory: Inventory) -> bool:
	if not missing(cost, inventory).is_empty():
		return false
	for item_id: String in cost:
		var from_stock: int = mini(get_stock(item_id), int(cost[item_id]))
		stock[item_id] = get_stock(item_id) - from_stock
		if stock[item_id] == 0:
			stock.erase(item_id)
		inventory.remove_item(item_id, int(cost[item_id]) - from_stock)
	changed.emit()
	return true


func has_room_for_unit() -> bool:
	return units.size() < unit_limit
