class_name Village
extends RefCounted
## Das Dorf: gemeinsamer Vorrat, Gebäude und Dorfbewohner.

signal changed

var stock: Dictionary = {}  ## Gegenstand (id aus items.json) -> Anzahl
var buildings: Array[Node3D] = []
var units: Array[Node3D] = []
var unit_limit: int  ## Leistungsgrenze aus settings.json
var tree_radius: int = Villager.TREE_SEARCH_RADIUS  ## so weit vom nächsten Lager holen die Leute Holz (beim Gegner aus ai.json)
var night_reach: float = 1.0  ## Anteil dieser Weite, den freie Leute gerade gehen: am Tag 1, nachts weniger (setzt World)
var research: Research  ## null in Tests ohne Forschung
var name: String = ""
var cloth: Color = Color.WHITE  ## Volksfarbe: Fahnen, Planen und Vorhänge seiner Häuser, Kleidung seiner Leute, dazu schlichte Formen ohne Modell
var nation: Dictionary = {}  ## sein Volk aus ai.json: was seine Leute ("people") und Häuser ("houses") am Umriss zeigt. Leer = wie alle
var icon: Texture2D  ## sein Fahnenzeichen für die Anzeige, null = keins
var is_foe: bool = false  ## Gegner der Figur: Über seinen Leuten steht immer ein rotes Dreieck, und ihre Lebensbalken sind rot mit hellem Rand
var spares_houses: bool = false  ## seine Leute greifen nur Leute an, keine Häuser (Räuber)
var main_building: Building  ## erstes fertiges Lager
var enemies: Array[Village] = []  ## die anderen Völker der Welt
var landmarks: Array[Node3D] = []  ## was niemandem gehört und doch im Weg steht: die Lager der Funde (dieselbe Liste für alle Völker, siehe Finds)
var raid: Array[Node3D] = []  ## Soldaten, die gerade ein anderes Volk angreifen (füllt AiVillage; davor warnt die Anzeige)
var leader: Node3D  ## die Figur des Spielers oder der Anführer des Gegner-Volks (für Gegner ein Ziel); zählt nicht zu den units
var planner: WorkPlanner  ## Entscheidungen der freien Dorfbewohner; null in Tests ohne (dann arbeiten sie nur ihre Aufgabe ab)
## Plätze für Treppen, die vergeben sind oder nicht taugen (WorkPlanner.stair_key).
## Steht nicht im Spielstand: Nach dem Laden sieht man dem Boden an, wo schon gegraben wurde.
var stairs: Dictionary[Vector3i, bool] = {}
var pits: Array[Array] = []  ## angefangene Treppen und einzelne Löcher: Was davon offen ist, fällt wieder zu (siehe Pits)
## Was in dieser Partie gezählt wurde: "enemy", "lost", "block", "raid", "leader" (für Ziele und Bilanz). Steht "incomplete" darin, ist der
## Spielstand von früher, und was davor geschah, fehlt.
var counts: Dictionary = {}


func _init(max_units: int) -> void:
	unit_limit = max_units


## Zählt ein Ereignis dieser Partie und meldet den neuen Stand: Ziele mit "count" in milestones.json warten darauf.
func count(what: String) -> void:
	counts[what] = int(counts.get(what, 0)) + 1
	if research != null:
		research.notice(what, "", counts[what])


func get_stock(item_id: String) -> int:
	return int(stock.get(item_id, 0))


func add_stock(item_id: String, amount: int) -> void:
	if amount <= 0:
		return
	stock[item_id] = get_stock(item_id) + amount
	changed.emit()
	if research != null:
		research.stock_added(item_id, amount)


## Gebäude aller Völker (eigene, fremde und herrenlose), z. B. als Hindernis beim Bauen.
func all_buildings() -> Array[Node3D]:
	var result: Array[Node3D] = buildings + landmarks
	for other: Village in enemies:
		result.append_array(other.buildings)
	return result


## Gehört dieser Block zu einem Haus, auch zu einem fremden, oder zu dem Boden, auf dem es steht? margin: oder liegt er so nah daneben.
func has_house_at(cell: Vector3i, margin: float = 0.0) -> bool:
	return all_buildings().any(func(building: Building) -> bool:
		return BuildMode.edit_area(building.origin, building.size).grow(margin).has_point(Vector3(cell) + Vector3.ONE * 0.5))


## Die Einheiten dieses Volkes, ganz hinten sein Anführer aus units.json (die Figur des Spielers ist keine Einheit).
func people() -> Array[Node3D]:
	var result: Array[Node3D] = units.duplicate()
	if leader is Villager:
		result.append(leader)
	return result


func all_units() -> Array[Node3D]:
	var result: Array[Node3D] = people()
	for other: Village in enemies:
		result.append_array(other.people())
	return result


## Zerstörtes Gebäude austragen. War es das Hauptlager, rückt das nächste fertige Lager nach (sonst keins).
func remove_building(building: Building) -> void:
	buildings.erase(building)
	if main_building == building:
		main_building = null
		for other: Node3D in buildings:
			if (other as Building).is_dropoff():
				main_building = other
				break
	changed.emit()


## Was zum Bezahlen fehlt (Gegenstand -> Anzahl), wenn Vorrat und Inventar zusammen nicht reichen.
## inventory = null: nur der Vorrat zählt (Gegner-Volk ohne Figur).
func missing(cost: Dictionary, inventory: Inventory) -> Dictionary:
	var result: Dictionary = {}
	for item_id: String in cost:
		var lacking: int = int(cost[item_id]) - get_stock(item_id) - (0 if inventory == null else inventory.count(item_id))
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
		if inventory != null:
			inventory.remove_item(item_id, int(cost[item_id]) - from_stock)
	changed.emit()
	return true


## Schon Bezahltes kommt in den Vorrat zurück. Nicht add_stock: Das zählte als gesammelt, und Bauen und Abbrechen brächte endlos
## Forschungspunkte.
func give_back(cost: Dictionary) -> void:
	for item_id: String in cost:
		stock[item_id] = get_stock(item_id) + int(cost[item_id])
	changed.emit()


## Wert nach der Forschung (z. B. mining_speed); ohne Forschung unverändert.
func stat(stat_name: String, base: float) -> float:
	return base if research == null else research.stat(stat_name, base)


## Platz für Dorfbewohner: Start-Platz des Zeitalters, "population" der fertigen Gebäude, dazu Forschung.
## Wer Platz braucht (negativ: der Wächter im Turm), braucht ihn ab der Baustelle. Sonst wären Türme in einem vollen Dorf umsonst.
func population_limit() -> int:
	var total: int = 0 if research == null else research.base_population()
	for building: Node3D in buildings:
		var places: int = int((building as Building).data.get("population", 0))
		if places < 0 or (building as Building).is_finished():
			total += places
	return int(stat("population", total))


## Forschungspunkte pro Sekunde aus fertigen Gebäuden ("research_per_second", z. B. Denkerhütte), dazu Forschung („Schreiber“).
func research_per_second() -> float:
	var total: float = 0.0
	for building: Node3D in buildings:
		if (building as Building).is_finished():
			total += float((building as Building).data.get("research_per_second", 0.0))
	return stat("research_speed", total)


## Einheiten, die gerade ausgebildet werden; ihr Platz ist schon vergeben.
func queued_units() -> int:
	var total: int = 0
	for building: Node3D in buildings:
		total += (building as Building).train_queue.size()
	return total


## So viele Einheiten darf das Dorf haben: Platz im Dorf, höchstens die Leistungsgrenze.
func unit_capacity() -> int:
	return unit_limit if research == null else mini(unit_limit, population_limit())


## So viele Plätze sind vergeben: an die Einheiten und an alle, die gerade ausgebildet werden.
func head_count() -> int:
	return units.size() + queued_units()


## Leute fertiger Lager, für die noch kein Platz ist; sie kommen, sobald einer frei wird.
func waiting_units() -> int:
	var total: int = 0
	for building: Node3D in buildings:
		total += (building as Building).waiting
	return total


func has_room_for_unit(places: int = 1) -> bool:
	return head_count() + places <= unit_capacity()


## Bringt eine Hütte noch Platz? An der Leistungsgrenze nicht mehr.
func can_grow() -> bool:
	return unit_capacity() < unit_limit


## Was dem Spieler zu sagen ist, wenn kein Platz ist.
func room_problem() -> String:
	return GameData.say("Kein Platz (%d von %d) – bau eine Hütte" if can_grow() else "Kein Platz (%d von %d)") % [head_count(), unit_capacity()]
