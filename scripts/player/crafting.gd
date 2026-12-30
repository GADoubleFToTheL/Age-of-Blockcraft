class_name Crafting
extends RefCounted
## Herstellen im Raster. Rezepte stehen in data/recipes.json: ein Muster ("pattern", Zeilen von oben nach unten;
## jedes Zeichen steht über "key" für einen Gegenstand, ein Leerzeichen für ein leeres Feld) und ein Ergebnis ("result").
## Das Muster darf im Raster beliebig verschoben und seitlich gespiegelt liegen.
## "at" nennt ein Gebäude, an dem es nur geht (z. B. die Schmiede), "requires_tech" eine nötige Forschung, "group" der Reiter im Fenster.

const SIZE: int = 3  ## Kantenlänge des großen Rasters (Werkbank, Schmiede)
const SMALL: int = 2  ## Kantenlänge des kleinen Rasters im Inventar


## Das Muster eines Rezepts als Zeilen von Gegenstand-ids ("" = leer).
static func rows_of(recipe: Dictionary) -> Array:
	var key: Dictionary = recipe.get("key", {})
	var rows: Array = []
	for line: String in recipe.get("pattern", []):
		var row: Array = []
		for letter: String in line:
			row.append(String(key.get(letter, "")))
		rows.append(row)
	return trimmed(rows)


## Schneidet leere Ränder weg: übrig bleibt das belegte Rechteck (leeres Raster = keine Zeile).
static func trimmed(rows: Array) -> Array:
	var top: int = rows.size()
	var bottom: int = -1
	var left: int = SIZE * SIZE
	var right: int = -1
	for y: int in rows.size():
		for x: int in (rows[y] as Array).size():
			if not String(rows[y][x]).is_empty():
				top = mini(top, y)
				bottom = maxi(bottom, y)
				left = mini(left, x)
				right = maxi(right, x)
	var result: Array = []
	for y: int in range(top, bottom + 1):
		var row: Array = []
		for x: int in range(left, right + 1):
			row.append(String(rows[y][x]) if x < (rows[y] as Array).size() else "")
		result.append(row)
	return result


## Zeilen aus den Feldern eines Rasters (Gegenstand-ids zeilenweise, width Spalten).
static func rows_from_cells(cells: Array, width: int) -> Array:
	var rows: Array = []
	for start: int in range(0, cells.size(), width):
		rows.append(cells.slice(start, start + width))
	return rows


## Welches Rezept liegt im Raster? Gibt seine id zurück, "" = keins.
static func find(cells: Array, width: int, recipes: Dictionary) -> String:
	var laid: Array = trimmed(rows_from_cells(cells, width))
	if laid.is_empty():
		return ""
	var mirrored: Array = laid.map(func(row: Array) -> Array:
		var copy: Array = row.duplicate()
		copy.reverse()
		return copy)
	for recipe_id: String in recipes:
		var wanted: Array = rows_of(recipes[recipe_id])
		if wanted == laid or wanted == mirrored:
			return recipe_id
	return ""


## Warum dieses Rezept hier (noch) nicht geht; leer = es geht.
## station: id des Gebäudes, an dem man steht ("" = kleines Raster im Inventar); buildings: data/buildings.json für die Namen.
static func problem(recipe: Dictionary, station: String, research: Research, buildings: Dictionary) -> String:
	var locked: String = "" if research == null else research.building_problem({"requires_tech": recipe.get("requires_tech", "")})
	if not locked.is_empty():
		return locked  # zuerst: Ohne die Forschung gibt es oft auch das Gebäude noch nicht
	var at: String = String(recipe.get("at", ""))
	if not at.is_empty() and at != station:
		return GameData.say("Geht nur hier: %s") % String(buildings.get(at, {}).get("name", at))
	if station.is_empty() and not fits(recipe, SMALL):
		return Controls.fill(GameData.say("Braucht das große Raster: %s im Dorf mit {interact} öffnen (bauen: {map_view}, dann Leiste unten)")
			% bench_name(buildings))
	return ""


## Name des ersten Gebäudes mit großem Raster ("opens": "crafting" in buildings.json), z. B. „Werkbank“.
static func bench_name(buildings: Dictionary) -> String:
	for building_id: String in buildings:
		if String(buildings[building_id].get("opens", "")) == "crafting":
			return String(buildings[building_id].get("name", building_id))
	return "?"


## Stellt her, was im Raster des Inventars liegt: Ergebnis in die Hand, aus jedem Feld ein Stück weg.
## Gibt false zurück (und verbraucht nichts), wenn kein Rezept liegt, es hier nicht geht oder die Hand belegt ist.
static func craft(inventory: Inventory, recipes: Dictionary, station: String, research: Research, buildings: Dictionary) -> bool:
	var recipe_id: String = find(inventory.grid_items(), SIZE, recipes)
	if recipe_id.is_empty() or not problem(recipes[recipe_id], station, research, buildings).is_empty():
		return false
	var result: Dictionary = recipes[recipe_id]["result"]
	if not inventory.take_to_hand(String(result["item"]), int(result.get("count", 1))):
		return false
	inventory.use_grid()
	return true


## Passt das Muster in ein Raster dieser Kantenlänge?
static func fits(recipe: Dictionary, size: int) -> bool:
	var rows: Array = rows_of(recipe)
	return rows.size() <= size and (rows.is_empty() or (rows[0] as Array).size() <= size)


## Was ein Rezept verbraucht: Gegenstand-id -> Stück, in der Reihenfolge des Musters.
static func ingredients(recipe: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for row: Array in rows_of(recipe):
		for item_id: String in row:
			if not item_id.is_empty():
				result[item_id] = int(result.get(item_id, 0)) + 1
	return result


## Die Zutaten zum Lesen, z. B. „3 Eisen, 2 Stock“.
static func ingredients_text(recipe: Dictionary, items: Dictionary) -> String:
	return BuildMode.cost_text(ingredients(recipe), items)


## So viel davon hat die Figur bei sich: Inventar, Hand und Raster.
static func at_hand(item_id: String, inventory: Inventory) -> int:
	var amount: int = inventory.count(item_id)
	for slot: Dictionary in [inventory.hand] + inventory.grid:
		if slot.get("item") == item_id:
			amount += int(slot["count"])
	return amount


## Was zum Herstellen noch fehlt.
static func lacking(recipe: Dictionary, inventory: Inventory) -> Dictionary:
	var result: Dictionary = ingredients(recipe)
	for item_id: String in result.keys():
		result[item_id] -= at_hand(item_id, inventory)
		if result[item_id] <= 0:
			result.erase(item_id)
	return result
