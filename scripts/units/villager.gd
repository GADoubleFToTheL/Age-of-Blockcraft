class_name Villager
extends Walker
## Dorfbewohner: sucht sich Arbeit, läuft hin, baut ab, bringt alles zum Lager, fängt von vorn an.
## Aufgaben (method in units.json): "trees" = Bäume fällen, "quarry" = Treppe in den Boden graben (Stein).
## Oberste Schicht: Laufen, Graben im Weg und Platz machen stehen darunter in Walker.
## Befehle aus der Kartenansicht: order_move (hingehen, warten), order_work (Arbeit an einer Stelle), order_follow, order_stop.
## Ohne Befehl entscheidet ein Sammler selbst (WorkPlanner, Werte aus data/work.json): welcher Rohstoff dem Dorf am meisten
## fehlt, wo er dicht unter der Oberfläche liegt (sonst Treppe), welche Baustelle Hilfe braucht. Ein Befehl gilt, bis release().
## Nachts holt er ohne Befehl nur, was nahe am Lager liegt, solange es dort etwas gibt (Village.night_reach).
## Sammler fliehen vor feindlichen Soldaten zum nächsten Lager (FLEE), außer sie folgen der Figur.
## Soldaten (units.json: "damage" > 0, keine "jobs") arbeiten nicht: Sie stehen bereit, greifen Feinde in Sichtweite
## von selbst an und folgen order_attack. Mit dem Block "ranged" in units.json schießen sie (Arrow), sonst schlagen sie zu.

signal died

const TREE_SEARCH_RADIUS: int = 48
const WAIT_SECONDS: float = 2.0
const ARRIVE_DISTANCE: float = 1.2  ## so nah (waagrecht) muss er an Baum oder Lager heran
const QUARRY_DISTANCE: int = 6  ## so weit vom Lager beginnt die Treppe
const QUARRY_MAX_STEPS: int = 10  ## danach eine neue Treppe (für tiefer liegende Rohstoffe mehr, siehe WorkPlanner.stair_steps)
const QUARRY_TRIES: int = 3  ## so oft versucht er eine Treppe erneut, bevor er sie aufgibt
const MOVE_ARRIVE: float = 0.6  ## so nah muss er an den befohlenen Punkt
const FOLLOW_DISTANCE: float = 2.5  ## so weit bleibt er hinter der Figur
const SCAN_SECONDS: float = 0.5  ## so oft hält ein Soldat nach Feinden Ausschau
const THROW_SECONDS: float = 0.2  ## so lange holt er zum Wurf aus, und so lange schwingt der Arm danach nach
const TURN_SECONDS: float = 0.2  ## so lange braucht er, um sich ganz umzudrehen
const REST_STEPS: int = 6  ## wer steht oder abbaut, rechnet nur jeden so vielten Schritt
const UNSEEN_STEPS: int = 2  ## ... wer nicht zu sehen ist, jeden so vielten (Teiler von REST_STEPS)
const UNSEEN_DISTANCE: float = 60.0  ## so viele Blöcke von der Kamera weg sieht man den Unterschied auch nicht
const CAMERA_CLOSE: float = 2.0  ## ist die Kamera so nah an ihm, rechnet er immer jeden Schritt (sie könnte gleich in ihm stecken)

var group: int = 0  ## Gruppe (1 bis 9), als die der Spieler ihn sich gemerkt hat; 0 = keine

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _target: Vector3i  ## Block, den er abbauen will
var _wait_left: float = 0.0
var _ignored: Dictionary = {}  ## Bäume, bei denen er nicht weiterkam
## Vorkommen (Zelle des Rohstoffs, nicht der Deckschicht), an die er nicht herankam oder über denen Gesperrtes liegt.
## shortcut: bleibt für diesen Sammler gesperrt, auch wenn das Erz darüber später erlaubt wird; bei Bedarf nach einer Forschung leeren.
var _bad_deposits: Dictionary = {}
var _deposit_cell: Vector3i  ## Vorkommen, zu dem _target gehört (_target kann die Deckschicht darüber sein)
var _quarry_origin: Vector3i  ## erster freier Block über dem Boden am Treppenanfang
var _quarry_direction: Vector3i
var _quarry_step: int = 0  ## 0 = noch keine Treppe angelegt
var _quarry_count: int = 0
var _quarry_fails: int = 0
var _leader: Node3D  ## wem er folgt
var _work_center: Vector3  ## Mittelpunkt für die Arbeitssuche, wenn ihm eine Stelle befohlen wurde
var _has_work_center: bool = false
var _site: Building  ## woran er baut oder repariert
var _sight_blocked: bool = false  ## Schütze: ein Block ist in der Schussbahn, er muss näher heran
var _siege: Node3D  ## das Gebäude, an dem er war, bevor er sich wehrte; null = keins
var _after_attack: State = State.IDLE  ## was er nach dem Kampf wieder tut
var _march: Variant = null  ## Vorrücken: bis dorthin (Vector3) greift er an, was er sieht; null = er geht nur hin
var _attack_left: float = 0.0  ## Sekunden bis zum nächsten Schlag
var _since_fight: float = 0.0  ## Sekunden seit dem letzten Treffer oder eigenen Schlag
var _scan_left: float = 0.0
var _ordered: bool = false  ## hat einen Befehl des Spielers: entscheidet nicht selbst
var _wanted_item: String = ""  ## Rohstoff, den er sich selbst ausgesucht hat
var _stair_steps: int = QUARRY_MAX_STEPS  ## so tief gräbt er die Treppe für diesen Rohstoff
var _target_is_deposit: bool = false  ## das Ziel ist ein gefundenes Vorkommen, kein Baum und keine Treppenstufe
var _calm_left: float = 0.0  ## Sekunden ohne Feind in der Nähe, bis die Flucht endet
var _step: int = randi() % REST_STEPS  ## zählt die Schritte; gestreut, damit nicht alle Stehenden im selben Schritt rechnen
var _rests: bool = false  ## er stand zuletzt fest auf dem Boden, fertig hingedreht und nicht vor der Kamera
var _unseen: bool = false  ## er war zuletzt nicht im Bild oder weit weg
var _after_flee: State = State.FIND


## Für den Spielstand: Art, Ort, Leben, Getragenes und der Befehl des Spielers.
## Was er gerade mitten im Tun war (Weg, halb abgebauter Block, Angriffsziel), wird nicht gespeichert:
## nach dem Laden sucht er sich das neu.
func save_state() -> Dictionary:
	var order: String = ""
	if is_following() or (is_attacking() and _after_attack == State.FOLLOW):
		order = "follow"  # auch mitten im Kampf (danach folgt er wieder) und nach X: ein Soldat folgt dann weiter
	elif _ordered and _has_work_center:
		order = "work"
	elif _ordered:
		order = "stay"
	return {"id": unit_id, "position": global_position, "health": health, "carried": carried.duplicate(), "job": job,
		"order": order, "center": _work_center, "group": group}


## Nach setup(). leader: die Figur, der er folgt (Befehl "follow").
func load_state(state: Dictionary, leader: Node3D) -> void:
	health = clampf(float(state.get("health", max_health)), 1.0, max_health)
	Combat.show_health(_health_bar, health / max_health, village)
	carried = (state.get("carried", {}) as Dictionary).duplicate()
	group = int(state.get("group", 0))
	match String(state.get("order", "")):
		"follow":
			if leader != null:
				order_follow(leader)
		"stay":
			order_stop()
		"work":  # arbeitet rund um die befohlene Stelle weiter; eine Treppe beginnt er dort neu
			_take_order()
			_work_center = state.get("center", global_position)
			_has_work_center = true


## Treffer: Rüstung aus units.json zieht ab. Bei 0 Leben verschwindet die Einheit (Getragenes geht verloren).
func take_damage(amount: float, attacker: Node3D = null, strength: float = 1.0) -> void:
	if health <= 0.0:
		return  # schon besiegt, wird in diesem Bild entfernt
	Combat.sound_battle(self, village, attacker)
	_since_fight = 0.0
	health -= Combat.damage_after_armor(amount, _stat("armor", float(_data.get("armor", 0.0))), strength)
	Combat.show_health(_health_bar, health / max_health, village)
	Effects.hit(_figure, attacker)
	Sounds.at("unit_died" if health <= 0.0 else "hurt", global_position)
	if health <= 0.0:
		if village != null:
			village.units.erase(self)
			if village.leader == self:
				village.leader = null
			village.changed.emit()  # ein Platz ist frei
		died.emit()
		Effects.fall(_figure)
		_figure = null  # sie gehört ihm nicht mehr
		queue_free()
		return
	Sounds.at("pain", global_position)
	if _flees():
		_flee()
	elif can_fight() and building_site() != null and Combat.nearest([attacker], global_position, _sight) != null:
		_attack(attacker, State.BUILD)  # wer baut, hält keine Ausschau: Er wehrt sich und baut danach weiter


func heal(amount: float) -> void:
	if health > 0.0:
		health = minf(health + amount, max_health)
		Combat.show_health(_health_bar, health / max_health, village)


## Wer eine Weile Ruhe hatte, wird von selbst gesund ("recovery" in work.json).
func _recover(delta: float) -> void:
	_since_fight += delta
	if health >= max_health or village == null or village.planner == null:
		return
	var recovery: Dictionary = village.planner.config.get("recovery", {})
	if _since_fight >= float(recovery.get("after", INF)):
		heal(float(recovery.get("share_per_second", 0.0)) * max_health * delta)


func is_following() -> bool:
	return _state == State.FOLLOW or (_state == State.MINE and _resume == State.FOLLOW)  # auch beim Wegräumen eines Hindernisses


func is_ordered() -> bool:
	return _ordered


func wanted_item() -> String:
	return _wanted_item


## Baustelle, an der er gerade baut oder zu der er unterwegs ist; sonst null.
func building_site() -> Building:
	var busy: bool = _state == State.BUILD or (_state == State.MINE and _resume == State.BUILD)
	return _site if busy and is_instance_valid(_site) else null


## Befehl aufheben (Taste X): Der Sammler entscheidet wieder selbst. Soldaten ändert das nicht.
func release() -> void:
	_ordered = false
	if get_jobs().is_empty():
		return
	_has_work_center = false
	_quarry_step = 0  # nicht an der befohlenen Treppe weitergraben
	_after_flee = State.FIND  # wird er mitten in der Flucht freigegeben, arbeitet er danach wieder
	if _state != State.FLEE:
		_state = State.FIND


## Ein Befehl des Spielers: ab jetzt entscheidet er nicht mehr selbst.
func _take_order() -> void:
	_ordered = true
	_wanted_item = ""
	_march = null
	_has_work_center = false  # eine alte Arbeitsstelle gilt nicht mehr (order_work setzt die neue danach)


## Hingehen und dort warten.
func order_move(point: Vector3) -> void:
	_take_order()
	_goal = point if village == null else Building.beside(point, village.all_buildings())
	_start_walk(State.MOVE)


## Vorrücken: hingehen und unterwegs alles angreifen, was in Sicht kommt. Danach geht es weiter bis zum Ziel.
func order_advance(point: Vector3) -> void:
	order_move(point)
	_march = _goal


## Hingehen und bauen oder reparieren, bis dort nichts mehr zu tun ist; danach zurück an die eigene Arbeit.
func order_build(site: Building) -> void:
	_site = site
	_goal = site.get_aabb().get_center()
	_start_walk(State.BUILD)


func order_stop() -> void:
	_take_order()
	_state = State.IDLE


## Angreifen, bis das Ziel besiegt ist. false: diese Einheit kämpft nicht (Sammler).
func order_attack(target: Node3D) -> bool:
	if _damage <= 0.0:
		return false
	_take_order()
	_attack(target, State.IDLE)
	return true


func is_attacking() -> bool:
	return _state == State.ATTACK or (_state == State.MINE and _resume == State.ATTACK)


## Steht sie bereit (kein Befehl in Arbeit, kein Kampf)?
func is_idle() -> bool:
	return _state == State.IDLE


## Kämpft diese Einheit (Soldat)? Sammler nicht.
func can_fight() -> bool:
	return _damage > 0.0


func sight() -> float:
	return _sight


## Wen sie gerade angreift; null, wenn niemanden (oder das Ziel schon besiegt ist).
func foe() -> Node3D:
	return _foe if is_attacking() and Combat.is_alive(_foe) else null


func _attack(target: Node3D, afterwards: State) -> void:
	_foe = target
	_siege = null
	_after_attack = afterwards
	_start_walk(State.ATTACK)


## Ausschau halten: Wer bereitsteht, folgt oder vorrückt, greift das Nächste in Sichtweite an. Wer ein Gebäude angreift, wendet sich
## zuerst Kämpfern zu und macht danach dort weiter: Sonst brächte ein einziger Verteidiger den ganzen Trupp um.
## Für die Angreifer des Gegner-Volks (raid) entscheidet AiVillage.
func _look_out() -> void:
	var siege: Node3D = null
	var targets: Array[Node3D] = []
	if _state == State.IDLE or _state == State.FOLLOW or (_state == State.MOVE and _march != null):
		targets = Combat.targets_of(village.enemies)
	elif foe() is Building and not self in village.raid:
		siege = _foe
		targets = Combat.targets_of(village.enemies, false).filter(func(target: Node3D) -> bool:
			return not target is Villager or (target as Villager).can_fight())
	var found: Node3D = Combat.nearest(targets, global_position, _sight)
	if found != null:
		_attack(found, _state if siege == null else _after_attack)
		_siege = siege


## Abstand zum Ziel von point (Füße) aus. Für Werfer zählt nur die Entfernung am Boden: Sonst wäre man auf einem Turm oder
## in einer tiefen Grube vor dem Anführer sicher und könnte sein Lager in Ruhe zerschießen.
func _distance_to_foe(point: Vector3, box: AABB) -> float:
	var from: Vector3 = point + Vector3(0.0, BODY_HEIGHT / 2.0, 0.0)
	if _throws:
		from.y = clampf(from.y, box.position.y, box.end.y)
	return Combat.distance_to_box(from, box)


## Freie Schussbahn zum Ziel? Wer verdeckt steht, sieht erst beim nächsten Ausschauen wieder nach (in jedem Bild wäre das zu viel Arbeit).
func _has_clear_shot(eye: Vector3) -> bool:
	return not (_sight_blocked and _scan_left < SCAN_SECONDS) and Combat.has_sight(_world, eye, _goal)


func order_follow(leader: Node3D) -> void:
	_take_order()
	_leader = leader
	_start_walk(State.FOLLOW)


## Arbeit an dieser Stelle: Baum fällen bzw. Treppe genau hier beginnen; danach weiter rund um diese Stelle.
## false, wenn hier kein Steinbruch angelegt werden darf (z. B. unter einem Gebäude).
func order_work(job_id: String, cell: Vector3i) -> bool:
	var method: String = String(_data.get("jobs", {}).get(job_id, {}).get("method", ""))
	if method == "quarry":
		var direction: Vector3i = axis_direction(global_position, Vector3(cell))
		var origin: Vector3i = cell + Vector3i.UP - direction  # so liegt der Boden von Stufe 1 genau auf dem geklickten Block
		if _quarry_blocked(origin, direction):
			return false
		_quarry_origin = origin
		_quarry_direction = direction
		_quarry_step = 1
		_quarry_fails = 0
	_take_order()
	_stair_steps = QUARRY_MAX_STEPS
	set_job(job_id)
	_work_center = Vector3(cell)
	_has_work_center = true
	_ignored.clear()
	_state = State.FIND  # Getragenes behält er und liefert es wie gewohnt ab
	return true


## Erster Auftrag, zu dem dieser Block gehört ("blocks" in units.json), sonst "".
static func job_for_block(jobs: Dictionary, block_name: String) -> String:
	for job_id: String in jobs:
		if block_name in (jobs[job_id].get("blocks", []) as Array):
			return job_id
	return ""


## Waagrechte Hauptrichtung von from nach to (nur x oder z); bei gleicher Stelle +x.
static func axis_direction(from: Vector3, to: Vector3) -> Vector3i:
	var d: Vector3 = to - from
	if is_zero_approx(d.x) and is_zero_approx(d.z):
		return Vector3i(1, 0, 0)
	if absf(d.x) >= absf(d.z):
		return Vector3i(int(signf(d.x)), 0, 0)
	return Vector3i(0, 0, int(signf(d.z)))


## Blöcke, die für Treppenstufe step (ab 1) frei werden: eine Spalte weiter, eine Lage tiefer, 3 Blöcke hoch.
## Reihenfolge von oben nach unten, so wie man sich hinunterarbeitet.
static func quarry_step_blocks(origin: Vector3i, direction: Vector3i, step: int) -> Array[Vector3i]:
	var column: Vector3i = origin + direction * step
	var floor_y: int = origin.y - step
	return [Vector3i(column.x, floor_y + 2, column.z), Vector3i(column.x, floor_y + 1, column.z),
		Vector3i(column.x, floor_y, column.z)]


## Raum, den eine ganze Treppe frei macht: von der obersten Lage der 1. Stufe bis zum Boden der letzten.
static func quarry_area(origin: Vector3i, direction: Vector3i, steps: int = QUARRY_MAX_STEPS) -> AABB:
	var first: Vector3i = quarry_step_blocks(origin, direction, 1)[0]
	var last: Vector3i = quarry_step_blocks(origin, direction, steps)[2]
	return AABB(Vector3(first), Vector3.ONE).merge(AABB(Vector3(last), Vector3.ONE))


## Nächster Baum um center, dessen Stamm noch steht: unterster Stammblock, oder null.
## is_log(pos) prüft den echten Block; ignored enthält Fußpunkte von Bäumen, die übersprungen werden sollen.
static func find_tree(generator: WorldGenerator, center: Vector3, radius: int, is_log: Callable, ignored: Dictionary) -> Variant:
	var cell_radius: int = ceili(radius / float(WorldGenerator.TREE_CELL))
	var center_cell := Vector2i(floori(center.x / WorldGenerator.TREE_CELL), floori(center.z / WorldGenerator.TREE_CELL))
	var trees: Array[Dictionary] = []
	for dz: int in range(-cell_radius, cell_radius + 1):
		for dx: int in range(-cell_radius, cell_radius + 1):
			var tree: Dictionary = generator.tree_in_cell(center_cell.x + dx, center_cell.y + dz)
			if tree.is_empty() or ignored.has(tree["base"]):
				continue
			var base: Vector3i = tree["base"]
			var distance: float = Vector2(base.x + 0.5 - center.x, base.z + 0.5 - center.z).length()
			if distance <= radius:
				tree["distance"] = distance
				trees.append(tree)
	trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	for tree: Dictionary in trees:
		for y: int in int(tree["height"]):
			var pos: Vector3i = tree["base"] + Vector3i(0, y, 0)
			if is_log.call(pos):
				return pos
	return null


func _physics_process(delta: float) -> void:
	# In einem großen Dorf stehen die meisten nur da, bauen ab oder sind gar nicht im Bild: Sie rechnen seltener, dafür gleich
	# für alle Schritte auf einmal. Wer kämpft, lässt keinen aus: Sonst träfen die Soldaten im Rücken der Figur seltener (gemessen).
	_step = (_step + 1) % REST_STEPS
	var rests: bool = _rests and _spot == null and (_state == State.IDLE or _state == State.MINE)
	var steps: int = REST_STEPS if rests else UNSEEN_STEPS if _unseen and _state != State.ATTACK else 1
	if _step % steps != 0:
		return
	delta *= steps
	buffs.tick(delta)
	_recover(delta)
	if _world == null or not _world.has_collision(Vector3i(global_position.floor())):
		velocity = Vector3.ZERO
		return  # Gelände (oder seine Kollision) noch nicht geladen: stehen bleiben statt durchzufallen
	visible = not _camera_inside()
	var turn: float = angle_difference(rotation.y, _heading)
	if absf(turn) > 0.001:
		rotation.y += clampf(turn, -PI / TURN_SECONDS * delta, PI / TURN_SECONDS * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	velocity.x = 0.0
	velocity.z = 0.0
	_attack_left -= delta
	if _damage > 0.0:
		_scan_left -= delta
		if _scan_left <= 0.0:  # nicht jedes Bild suchen
			_scan_left = SCAN_SECONDS
			_look_out()
	elif _flees():
		_scan_left -= delta
		if _scan_left <= 0.0:
			_scan_left = SCAN_SECONDS
			if soldier_near(village.enemies, global_position, float(village.planner.config.get("flee_radius", 10.0))):
				_flee()
			elif _state == State.FLEE:
				_calm_left -= SCAN_SECONDS
				if _calm_left <= 0.0:
					_state = _after_flee
	match _state:
		State.FIND:
			_find_work()
		State.FLEE:
			var refuge: Building = _nearest_dropoff()
			if refuge != null and _distance_to_box(refuge.get_aabb()) >= ARRIVE_DISTANCE:
				_walk(delta)  # am Lager angekommen bleibt er stehen, bis es ruhig ist
		State.IDLE:
			_make_room(delta, func(_point: Vector3) -> bool: return true)
		State.WAIT:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_state = State.FIND
		State.FOLLOW:
			if not is_instance_valid(_leader):
				_state = State.IDLE
			else:
				_goal = _leader.global_position
				_walk(delta)
		State.BUILD:
			if not is_instance_valid(_site) or not _site.needs_work():
				_state = State.FIND
			elif _distance_to_box(_site.get_aabb()) < ARRIVE_DISTANCE:
				_site.add_work(delta * _stat("build_speed", 1.0))
			else:
				_walk(delta)
		State.ATTACK:
			if not Combat.is_alive(_foe):
				if Combat.is_alive(_siege):
					_attack(_siege, _after_attack)
				else:
					_foe = null
					if _march != null:
						_goal = _march  # stand auf dem Gegner
					_start_walk(_after_attack)
			else:
				var box: AABB = Combat.box_of(_foe)
				_goal = box.get_center()
				var eye: Vector3 = global_position + Vector3(0.0, BODY_HEIGHT - 0.2, 0.0)
				var in_range: bool = _distance_to_foe(global_position, box) <= _attack_range
				# Gerät er beim Umgehen aus der Reichweite, bleibt die Bahn verdeckt: sonst kehrte er vor langen Mauern sofort wieder um.
				# Werfer treffen wie Nahkämpfer auch durch Wände: Sonst schützten ein paar Blöcke Erde ganz vor dem Anführer.
				var blocked: bool = (in_range or _sight_blocked) and not _ranged.is_empty() and not _throws and not _has_clear_shot(eye)
				if blocked != _sight_blocked:
					_sight_blocked = blocked
					_path_planned = false  # das Ziel des Wegs ändert sich: bis auf Schussweite oder ganz heran
				if not in_range or blocked:
					_walk(delta)
					if _throws:
						_attack_left = maxf(_attack_left, THROW_SECONDS)  # ausholen kann er erst, wenn er steht
				else:
					_make_room(delta, func(point: Vector3) -> bool:
						return _distance_to_foe(point, box) <= _attack_range - 0.1)
					_heading = atan2(global_position.x - _goal.x, global_position.z - _goal.z)
					if _attack_left <= 0.0 and absf(angle_difference(rotation.y, _heading)) < PI / 6.0:  # erst hindrehen
						_attack_left = _stat("attack_cooldown", _attack_cooldown)
						_since_fight = 0.0
						if _ranged.is_empty():
							Sounds.at(String(_data.get("strike", "strike")), eye)
							_foe.call("take_damage", _stat("damage", _damage), self)
						else:
							Arrow.shoot(get_parent(), eye, _foe, _stat("damage", _damage), _ranged, self, _world)
							if _figure != null:
								_figure.flash(float(_ranged.get("flash", 0.0)))
		State.WALK, State.RETURN, State.MOVE:
			_walk(delta)
		State.MINE:
			_mine(delta)
	# Wer arbeitet oder wartet, macht nur der Figur des Spielers Platz, und nur so weit, dass er von dort weitermachen kann:
	# sonst müsste er gleich zurück.
	if _state in [State.MINE, State.BUILD, State.WAIT, State.FLEE] and (_spot != null or _in_player(global_position)):
		_make_room(delta, _can_go_on_from)
	if _figure != null:
		var attacking: bool = _state == State.ATTACK
		var armed: bool = _figure.is_armed()
		if _throws:  # den Arm bewegt er nur für den Wurf selbst; ist der Speer weg, bleibt die Hand einen Augenblick leer
			var thrown: bool = _attack_left > _stat("attack_cooldown", _attack_cooldown) - THROW_SECONDS
			attacking = attacking and (thrown or _attack_left < THROW_SECONDS)
			armed = armed and not attacking
			_figure.show_weapon(not thrown)
		_figure.play(Figure.animation_for(Vector2(velocity.x, velocity.z).length() > 0.1,
			_state == State.MINE or _state == State.BUILD, attacking, armed, _figure.lift(is_on_floor(), velocity.y)))
	# Wer auf festem Boden stehen bleibt, muss dafür nicht gegen das Gelände geprüft werden: Das ist das Teuerste an ihm.
	if not rests or not velocity.is_zero_approx() or not _world.is_solid(Vector3i((global_position + Vector3.DOWN * 0.1).floor())):
		velocity *= steps  # move_and_slide bewegt ihn immer nur um einen Schritt
		move_and_slide()
		velocity /= steps
	var close: bool = _camera_inside(CAMERA_CLOSE)
	_rests = not close and is_on_floor() and _is_standing(self) and absf(angle_difference(rotation.y, _heading)) < 0.001
	var camera: Camera3D = get_viewport().get_camera_3d()
	_unseen = not close and camera != null and (not camera.is_position_in_frustum(global_position + Vector3.UP)
		or camera.global_position.distance_squared_to(global_position) > UNSEEN_DISTANCE * UNSEEN_DISTANCE)


func _find_work() -> void:
	if get_jobs().is_empty():
		_state = State.IDLE  # Soldat (z. B. nach dem Mitbauen): bereit stehen, sonst hielte er nie wieder Ausschau
		return
	var full: bool = carried_total() >= _carry_limit()
	if full and (not _is_free() or _nearest_dropoff() != null):
		_start_return()
		return
	var target: Variant = null
	if not _is_free():
		target = _find_target()
	else:
		var site: Building = WorkPlanner.site_needing_builder(village.buildings, _builders(),
			int(village.planner.config.get("builders_per_site", 2)), global_position, village.leader != self)
		# Der Anführer des Gegners repariert nicht, die Figur tut es auch nicht: Ohne Sammler klopfte er sonst am alten Lager, statt ein neues zu bauen.
		if site != null:
			order_build(site)  # kein Befehl: danach entscheidet er wieder selbst
			return
		if full:
			_start_return()  # voll und kein Lager: warten (eine Lager-Baustelle hätte er oben trotzdem gebaut)
			return
		# Nachts bleibt er nahe am Lager. Wer da noch mit einer angefangenen Ladung draußen steht, macht sie dort voll und kommt dann heim.
		if village.night_reach < 1.0 and (carried_total() == 0 or _is_near_camp(global_position)):
			target = _choose_work(true)
		if target == null:  # am Tag, oder in der Nähe ist gar nichts zu tun: Herumstehen soll niemand
			target = _choose_work()
	if target == null:
		if carried_total() > 0:
			_start_return()  # keine Arbeit: wenigstens das Getragene abliefern
			return
		_state = State.WAIT
		_wait_left = WAIT_SECONDS * randf_range(0.75, 1.25)  # gestreut: sonst suchen alle Wartenden im selben Bild (ruckelt)
		return
	_target = target
	_start_walk(State.WALK)


## Ein freier Sammler sucht sich Rohstoff und Ziel, was dem Dorf am meisten fehlt zuerst; null = nichts zu tun.
## near: nur, was nahe am Lager liegt.
func _choose_work(near: bool = false) -> Variant:
	var skipped: Dictionary = {}  # Rohstoffe, von denen er gerade nichts findet
	if carried_total() == 0 or _wanted_item.is_empty():  # eine angefangene Ladung macht er mit demselben Rohstoff voll
		_choose_item(skipped)
	while not _wanted_item.is_empty():
		var target: Variant = _find_target(near)
		if target != null and (not near or _is_near_camp(_goal)):
			return target
		skipped[_wanted_item] = true
		_choose_item(skipped)
	return null


## Nächster Block seiner Arbeit (setzt auch _goal, wo er sich dafür hinstellt); null = gerade nichts zu finden.
## near: Er sucht nur nahe am Lager. Offen Liegendes gräbt er dann nur ab, wenn es dem Dorf fehlt, sonst entstünde dort Nacht für Nacht
## eine große Grube. Eine Treppe, die weit draußen angekommen ist, bleibt, wie sie ist, sonst finge er für jeden Rohstoff eine neue an.
func _find_target(near: bool = false) -> Variant:
	var target: Variant = null
	_target_is_deposit = false
	if _method == "trees":
		var home: Vector3 = _work_center if _has_work_center else _home_position()
		target = find_tree(_world.generator, home, TREE_SEARCH_RADIUS if village == null else village.tree_radius,
			func(pos: Vector3i) -> bool: return _world.block_at(pos) == "log" and not _carries_torch(pos), _ignored.merged(_world.growing_trees).merged(_taken_trees()))
		if target != null:
			_goal = Vector3(target.x + 0.5, _tree_base_of(target).y, target.z + 0.5)  # er steht am Fuß, auch wenn unten schon gefällt ist
		else:
			_ignored.clear()  # nichts mehr gefunden: beim nächsten Mal auch die übersprungenen Bäume wieder versuchen
	elif _method == "quarry":
		if _is_free():
			if _wanted_item in (village.planner.config.get("follow_veins_of", []) as Array) \
					and (not near or village.planner.is_short_of(_wanted_item, village.stock)):
				target = _find_deposit()
				if target != null:
					_target_is_deposit = true
					_goal = Vector3(target) + Vector3(0.5, 1.0, 0.5)
					return target
			if not _wanted_item in (village.planner.config.get("dig_stairs_for", []) as Array):
				return null  # liegt nur offen oder gar nicht (z. B. Lehm): keine Treppe dafür
			if near and _quarry_step > 0 and not _is_near_camp(_stair_position()):
				return null
		target = _next_quarry_block()
		if target != null:
			_goal = _stair_position()
	return target


## Entscheidet er selbst? Nur Sammler ohne Befehl, in einem Dorf mit Planer.
func _is_free() -> bool:
	return not _ordered and village != null and village.planner != null and not get_jobs().is_empty()


## Sucht sich den Rohstoff aus, der dem Dorf am meisten fehlt (WorkPlanner.pick_item), und die Aufgabe dazu.
## skipped: Rohstoffe, die er in dieser Runde schon vergeblich gesucht hat.
func _choose_item(skipped: Dictionary) -> void:
	var planner: WorkPlanner = village.planner
	var jobs_by_item: Dictionary = WorkPlanner.gatherable(get_jobs(), _world.blocks, village.research)
	var allowed: Array = jobs_by_item.keys().filter(func(item_id: String) -> bool: return not skipped.has(item_id))
	var busy: Dictionary = {}
	for node: Node3D in village.units:
		var other := node as Villager
		if other != null and other != self and not other._wanted_item.is_empty():
			busy[other._wanted_item] = int(busy.get(other._wanted_item, 0)) + 1
	_wanted_item = WorkPlanner.pick_item(planner.config.get("wanted_stock", {}), village.stock, planner.needs, busy,
		_carry_limit(), allowed, planner.config.get("per_trip", {}))
	if not _wanted_item.is_empty():
		set_job(String(jobs_by_item[_wanted_item]))
		_stair_steps = WorkPlanner.stair_steps(_wanted_item, _world.blocks, WorldGenerator.DIRT_DEPTH, QUARRY_MAX_STEPS, _stair_limit())


## Nächstes erkundetes Vorkommen seines Rohstoffs; liegt Erde darüber, zuerst die Deckschicht. null = keins bekannt.
func _find_deposit() -> Variant:
	var names: Array[String] = WorkPlanner.blocks_dropping(_wanted_item, _world.blocks)
	var found: Variant = WorkPlanner.nearest_deposit(village.planner.known, names, global_position, INF,
		func(cell: Vector3i) -> bool: return _deposit_blocked(cell) or not _world.block_at(cell) in names)  # Gemerktes kann veraltet sein
	if found == null:
		return null
	var cell: Vector3i = found
	_deposit_cell = cell
	for i: int in 3:
		if not _world.is_ground(cell + Vector3i.UP):  # Laub, Stamm und Fackel sind keine Deckschicht
			break
		cell += Vector3i.UP
	return cell


## Stelle, an der er nicht abbauen soll: daran schon gescheitert, unter einem Gebäude, einer Fackel oder einem See (auch auf der Deckschicht darüber).
func _deposit_blocked(cell: Vector3i) -> bool:
	if _bad_deposits.has(cell) or range(4).any(func(i: int) -> bool: return _is_spared(cell + Vector3i.UP * i)):
		return true
	for building: Node3D in village.all_buildings():
		var other := building as Building
		if BuildMode.edit_area(other.origin, other.size).grow(1.0).has_point(Vector3(cell) + Vector3(0.5, 0.5, 0.5)):
			return true
	return false


## Lässt er diesen Block beim Sammeln stehen? Mit ihm fiele eine Fackel, oder es käme Wasser aus dem See nach.
func _is_spared(cell: Vector3i) -> bool:
	return _carries_torch(cell) or _world.holds_water(cell)


## Bäume, an denen schon ein anderer aus dem Dorf arbeitet oder zu denen er unterwegs ist (Fußpunkt -> true).
## Ohne das laufen alle zum selben Baum, und nur der Erste bekommt Holz.
func _taken_trees() -> Dictionary:
	var result: Dictionary = {}
	for node: Node3D in ([] as Array[Node3D] if village == null else village.units):
		var other := node as Villager
		if other != null and other != self and other._method == "trees" \
				and (other._state == State.WALK or (other._state == State.MINE and other._resume == State.WALK)):
			result[_tree_base_of(other._target)] = true
	return result


## Wie viele andere an welcher Baustelle bauen (oder dorthin unterwegs sind).
func _builders() -> Dictionary:
	var result: Dictionary = {}
	for node: Node3D in village.units:
		var other := node as Villager
		var site: Building = null if other == null or other == self else other.building_site()
		if site != null:
			result[site] = int(result.get(site, 0)) + 1
	return result


## shortcut: Treppen ab 14 Stufen findet die Wegsuche (300 Zellen) nur vom Treppenanfang aus. Kommt er von der Seite,
## gibt er sie nach drei Versuchen auf und beginnt eine neue; bei Bedarf zuerst zum Treppenanfang laufen lassen.
func _stair_limit() -> int:
	return QUARRY_MAX_STEPS if village == null or village.planner == null \
		else int(village.planner.config.get("max_stair_steps", QUARRY_MAX_STEPS))


## Flieht dieser Dorfbewohner vor Gefahr? Sammler ja (in einem Dorf mit Planer), Soldaten und Folger nicht.
func _flees() -> bool:
	return _damage <= 0.0 and village != null and village.planner != null and not is_following()


## Zum nächsten eigenen Lager laufen und dort warten, bis "calm_seconds" lang kein Feind in der Nähe war.
func _flee() -> void:
	_calm_left = float(village.planner.config.get("calm_seconds", 6.0))
	if _state == State.FLEE or (_state == State.MINE and _resume == State.FLEE):
		return
	var refuge: Building = _nearest_dropoff()
	if refuge == null:
		return  # kein Lager: er arbeitet weiter
	_after_flee = State.IDLE if _ordered and not _has_work_center else State.FIND  # nur wer warten sollte, wartet danach wieder
	_goal = refuge.get_aabb().get_center()
	_start_walk(State.FLEE)


## Ist ein kampffähiger Gegner (Einheit mit Schaden) dieser Völker näher als radius?
static func soldier_near(villages: Array[Village], from: Vector3, radius: float) -> bool:
	for node: Node3D in Combat.targets_of(villages, false):
		var unit := node as Villager
		if unit != null and unit._damage > 0.0 and unit.global_position.distance_to(from) < radius:
			return true
	return false


## Nächster feste Block der Treppe; legt bei Bedarf eine neue Treppe an. null, wenn keine Treppe möglich ist.
func _next_quarry_block() -> Variant:
	for i: int in (_stair_steps + 1) * 2:
		if _quarry_step == 0 or _quarry_step > _stair_steps:
			if not _start_quarry():
				return null
		var cells: Array[Vector3i] = quarry_step_blocks(_quarry_origin, _quarry_direction, _quarry_step)
		if cells.any(_is_spared):  # inzwischen steht dort eine Fackel oder Wasser: neue Treppe anfangen
			_quarry_step = 0
			continue
		for cell: Vector3i in cells:
			if _world.is_solid(cell):
				return cell
		_quarry_step += 1  # Stufe schon frei (z. B. alte Treppe): weiter
	return null


## Wo er in seiner Treppe gerade gräbt: auf der Stufe davor (jede Stufe liegt eine Lage tiefer).
func _stair_position() -> Vector3:
	return Vector3(_quarry_origin + _quarry_direction * (_quarry_step - 1)) + Vector3(0.5, 1.0 - _quarry_step, 0.5)


## Neue Treppe: abwechselnd in alle vier Richtungen vom Lager weg, jede Runde etwas weiter und versetzt.
func _start_quarry() -> bool:
	var dropoff: Building = _nearest_dropoff()
	if dropoff == null and not _has_work_center:
		return false
	var direction: Vector3i = QUARRY_DIRECTIONS[_quarry_count % QUARRY_DIRECTIONS.size()]
	var round_number: int = floori(_quarry_count / float(QUARRY_DIRECTIONS.size()))
	_quarry_count += 1
	var side := Vector3i(-direction.z, 0, direction.x)
	var center := Vector3i((_work_center if _has_work_center else dropoff.get_aabb().get_center()).floor())
	var start: Vector3i = center + direction * (QUARRY_DISTANCE + round_number * 2) + side * (round_number * 3)
	var y: int = _world.ground_y(start.x, start.z, center.y + 20, 60)
	if y < -999 or not _world.is_loaded(Vector3i(start.x, y, start.z), 3):
		return false
	var origin := Vector3i(start.x, y, start.z)
	if _quarry_blocked(origin, direction) or range(1, _stair_limit() + 1).any(func(step: int) -> bool:
			return quarry_step_blocks(origin, direction, step).any(_is_spared)):
		return false  # würde unter einem Gebäude, einer Fackel oder einem See graben; beim nächsten Mal andere Richtung
	_quarry_origin = origin
	_quarry_fails = 0
	_quarry_direction = direction
	_quarry_step = 1
	return true


func _quarry_blocked(origin: Vector3i, direction: Vector3i) -> bool:
	var area: AABB = quarry_area(origin, direction, _stair_limit())
	for building: Node3D in village.all_buildings():
		var other := building as Building
		if area.intersects(BuildMode.edit_area(other.origin, other.size)):
			return true
	return false


func _start_return() -> void:
	var dropoff: Building = _nearest_dropoff()
	if dropoff == null:
		_state = State.WAIT
		_wait_left = WAIT_SECONDS
		return
	_goal = dropoff.get_aabb().get_center()
	_start_walk(State.RETURN)


## Steht die Baustelle nicht mehr, gilt die Stelle, an der sie stand (_goal).
func _path_target() -> Array:
	match _state:
		State.RETURN, State.FLEE:
			var dropoff: Building = _nearest_dropoff()
			if dropoff != null:
				return [dropoff.get_aabb(), 1.0]
		State.BUILD:
			if is_instance_valid(_site):
				return [_site.get_aabb(), 1.0]
		State.ATTACK:
			return [Combat.box_of(_foe), 1.0 if _sight_blocked else maxf(0.8, _attack_range - 0.6)]
		State.WALK:
			return [AABB(_goal, Vector3.ZERO), 1.5]
		State.FOLLOW:
			return [AABB(_goal, Vector3.ZERO), 2.0]
	return super()


## Darf ein Folger auf dieses Feld ausweichen? Nur, wenn er dort noch nah genug am Anführer steht, um stehen zu bleiben;
## sonst liefe er gleich wieder zurück (Hin und Her).
static func follow_spot_ok(point: Vector3, leader: Vector3) -> bool:
	return Vector2(point.x - leader.x, point.z - leader.z).length() < FOLLOW_DISTANCE - 0.1


## Kann er von dieser Stelle aus weitermachen, womit er gerade beschäftigt ist?
func _can_go_on_from(point: Vector3) -> bool:
	match _state:
		State.MINE:
			return _can_reach(_mine_cell, point)
		State.BUILD, State.FLEE:
			return _distance_to_box(_path_target()[0], point) < ARRIVE_DISTANCE
	return true


func _arrive(delta: float, distance: float) -> bool:
	if _state == State.RETURN:
		var dropoff: Building = _nearest_dropoff()
		if dropoff != null and _distance_to_box(dropoff.get_aabb()) < ARRIVE_DISTANCE:
			_deposit()
			return true
	elif _state == State.WALK and distance < ARRIVE_DISTANCE + 1.0 and _can_reach(_target):
		_begin_mining(_target, State.WALK)
		return true
	elif _state == State.MOVE and distance < MOVE_ARRIVE:
		_state = State.IDLE
		return true
	elif _state == State.FOLLOW and distance < FOLLOW_DISTANCE:
		_stuck_time = 0.0  # nah genug: stehen bleiben, das ist kein Feststecken
		_best_distance = INF
		_make_room(delta, func(point: Vector3) -> bool: return follow_spot_ok(point, _goal))
		return true
	return false


func _give_up() -> void:
	super()
	if _state == State.MOVE:
		_state = State.IDLE  # kommt nicht hin: bleibt stehen, wo er ist
	elif _state == State.FOLLOW or _state == State.BUILD or _state == State.ATTACK or _state == State.FLEE:
		_start_walk(_state)  # Befehl nicht vergessen: weiter versuchen
	elif _state == State.WALK:
		if _target_is_deposit:
			_bad_deposits[_deposit_cell] = true  # an dieses Vorkommen kommt er nicht heran
		elif _method == "trees":
			_ignored[_tree_base_of(_target)] = true  # diesen Baum nicht mehr versuchen
		else:
			_quarry_fails += 1  # vielleicht stand nur kurz jemand im Weg: erst nach mehreren Versuchen aufgeben
			if _quarry_fails >= QUARRY_TRIES:
				_quarry_step = 0  # neue Treppe anfangen
		_state = State.FIND
	else:
		_state = State.WAIT  # auf dem Rückweg: kurz warten, dann neuer Anlauf zum Lager
		_wait_left = WAIT_SECONDS


func _mine(delta: float) -> void:
	var block_name: String = _world.block_at(_mine_cell)
	if block_name.is_empty() or _world.is_torch(_mine_cell):  # inzwischen hat jemand anderes gegraben und dort eine Fackel aufgestellt
		_after_mining()
		return
	if _mine_locked(block_name):
		return
	var duration: float = mining_duration(float(_world.blocks.get(block_name, {}).get("hardness", 0.0)))
	_mine_progress += delta / maxf(duration, 0.05)
	if Sounds.at(Sounds.of_block("hit", _world.blocks.get(block_name, {})), Vector3(_mine_cell) + Vector3.ONE * 0.5, self):
		Effects.chips(AABB(_mine_cell, Vector3.ONE), global_position + Vector3.UP, _world.blocks.get(block_name, {}), 2)
	if _mine_progress < 1.0:
		return
	_world.remove(_mine_cell)
	var drop: Dictionary = BlockInteraction.get_drop(_world.blocks.get(block_name, {}))
	if not drop.is_empty() and _wants(drop["item"]) and picks_up(_resume, carried_total(), _carry_limit()):
		carried[drop["item"]] = int(carried.get(drop["item"], 0)) + int(drop["amount"])
	_after_mining()


## Gesperrter Block (z. B. Erz vor der Bronzezeit): Arbeitsziel überspringen, Hindernis ohne Ertrag wegräumen.
## Ohne das würde er endlos davor stehen. true = erledigt, nicht weiter abbauen. Ein Arbeitsziel ist auch gesperrt, wenn dort Wasser einbräche.
func _mine_locked(block_name: String) -> bool:
	var is_target: bool = _resume == State.WALK and _mine_cell == _target
	if not (is_target and _world.flood_of(_mine_cell) == null) and (village == null or village.research == null \
			or village.research.mine_problem(_world.blocks.get(block_name, {})).is_empty()):
		return false
	if is_target:
		if _target_is_deposit:
			_bad_deposits[_deposit_cell] = true  # Gesperrtes liegt darüber: sonst liefe er endlos wieder hin
		elif _method == "trees":
			_ignored[_tree_base_of(_target)] = true
		else:
			_quarry_step = 0  # neue Treppe anfangen
		_state = State.FIND
	else:
		_world.remove(_mine_cell)
		_after_mining()
	return true


## Freie Dorfbewohner heben nur auf, was das Dorf haben will (Wunsch-Vorrat oder aktueller Bedarf): Erde über einem
## Vorkommen würde sonst ihre Tragkraft füllen. Mit Befehl sammeln sie wie bisher alles.
func _wants(item_id: String) -> bool:
	var config: Dictionary = village.planner.config if _is_free() else {}
	return not _is_free() or (config.get("wanted_stock", {}) as Dictionary).has(item_id) \
		or item_id in (config.get("also_pick_up", []) as Array) or village.planner.needs.has(item_id)  # z. B. Kristall aus der Treppe


## Hebt er ein abgebautes Hindernis auf? Bei der Arbeit und auf dem Rückweg immer (lieber etwas mehr tragen,
## das bleibt wenig). Bei Befehlen (Hingehen, Folgen, Bauen) nur, solange Platz ist: Ein Weg quer durch einen Berg
## würde sonst unbegrenzt einsammeln. Was nicht mehr passt, bleibt nicht liegen, es geht verloren.
static func picks_up(resume: State, carried_now: int, capacity: int) -> bool:
	return resume == State.WALK or resume == State.RETURN or carried_now < capacity


func _after_mining() -> void:
	if _resume != State.WALK or _mine_cell != _target:  # Hindernis (auch bei einem Befehl): danach weiter wie vorher
		if _resume == State.WALK and carried_total() >= _carry_limit():
			_start_return()  # das Hindernis hat ihn voll gemacht
		else:
			_start_walk(_resume)  # Hindernis weg: weiterlaufen
		return
	_quarry_fails = 0  # es geht voran
	if carried_total() >= _carry_limit():
		_start_return()
		return
	# Stamm von unten nach oben fällen
	var above: Vector3i = _target + Vector3i.UP
	if _method == "trees" and _world.block_at(above) == "log" and _can_reach(above):
		_target = above
		_begin_mining(above, State.WALK)
		return
	# Ader: liegt neben dem abgebauten Block mehr vom gesuchten Rohstoff, dort weiter
	if _is_free() and _wanted_item in (village.planner.config.get("follow_veins_of", []) as Array):
		var vein: Variant = WorkPlanner.vein_neighbor(_target, WorkPlanner.blocks_dropping(_wanted_item, _world.blocks),
			_world.block_at, _deposit_blocked)
		if vein != null:
			_target = vein
			_deposit_cell = vein
			_target_is_deposit = true
			if _can_reach(vein):
				_begin_mining(vein, State.WALK)
			else:
				_goal = Vector3(vein) + Vector3(0.5, 1.0, 0.5)
				_start_walk(State.WALK)
			return
	_state = State.FIND


func _deposit() -> void:
	for item_id: String in carried:
		village.add_stock(item_id, int(carried[item_id]))
	carried.clear()
	_state = State.FIND


func _can_reach(cell: Vector3i, point: Vector3 = global_position) -> bool:
	var eye: Vector3 = point + Vector3(0.0, 1.5, 0.0)
	return eye.distance_to(Vector3(cell) + Vector3(0.5, 0.5, 0.5)) <= _reach


func _home_position() -> Vector3:
	var dropoff: Building = _nearest_dropoff()
	return dropoff.get_aabb().get_center() if dropoff != null else global_position


## Liegt dieser Punkt so nahe an einem Lager, dass freie Leute auch nachts hingehen?
func _is_near_camp(point: Vector3) -> bool:
	var camp: Building = _nearest_dropoff(point)
	return camp != null and _distance_to_box(camp.get_aabb(), point) <= village.tree_radius * village.night_reach


func _nearest_dropoff(point: Vector3 = global_position) -> Building:
	var best: Building = null
	var best_distance: float = INF
	for node: Node3D in village.buildings:
		var building := node as Building
		if building != null and building.is_dropoff():
			var distance: float = _distance_to_box(building.get_aabb(), point)
			if distance < best_distance:
				best_distance = distance
				best = building
	return best


## Waagrechter Abstand vom Dorfbewohner (oder von point) zum Rand eines Kastens.
func _distance_to_box(box: AABB, point: Vector3 = global_position) -> float:
	var nearest := Vector2(clampf(point.x, box.position.x, box.end.x), clampf(point.z, box.position.z, box.end.z))
	return nearest.distance_to(Vector2(point.x, point.z))


## Fußpunkt des Baums, zu dem ein Stammblock gehört (der unterste Stamm liegt auf dem Gras).
func _tree_base_of(cell: Vector3i) -> Vector3i:
	var tree: Dictionary = _world.generator.tree_in_cell(floori(cell.x / float(WorldGenerator.TREE_CELL)),
		floori(cell.z / float(WorldGenerator.TREE_CELL)))
	return tree.get("base", cell)
