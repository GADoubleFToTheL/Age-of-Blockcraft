class_name Unit
extends Walker
## Befehle und Kampf einer Einheit: was sie in jedem Rechenschritt tut, wohin sie soll, wen sie angreift, wo sie baut, wovor sie flieht.
## Mittlere der drei Schichten Walker, Unit und Villager. Nur hier steht _physics_process: Jeder Zustand (State) hat dort seinen Zweig.
## Arbeit suchen und abbauen kann erst der Villager, er überschreibt _find_work und _mine.
## Befehle aus der Kartenansicht: order_move (hingehen, warten), order_work (Arbeit an einer Stelle, siehe Villager), order_follow, order_stop.
## Sammler fliehen vor feindlichen Soldaten zum nächsten Lager (FLEE), außer sie folgen der Figur.
## Soldaten (units.json: "damage" > 0, keine "jobs") arbeiten nicht: Sie stehen bereit, greifen Feinde in Sichtweite
## von selbst an und folgen order_attack. Mit dem Block "ranged" in units.json schießen sie (Arrow), sonst schlagen sie zu.

signal died

const ARRIVE_DISTANCE: float = 1.2  ## so nah (waagrecht) muss er an Baum oder Lager heran
const MOVE_ARRIVE: float = 0.6  ## so nah muss er an den befohlenen Punkt
const FOLLOW_DISTANCE: float = 2.5  ## so weit bleibt er hinter der Figur
const SCAN_SECONDS: float = 0.5  ## so oft hält ein Soldat nach Feinden Ausschau
const CHASE: float = 2.0  ## so viele Sichtweiten weit läuft er von selbst jemandem nach
const THROW_SECONDS: float = 0.2  ## so lange holt er zum Wurf aus, und so lange schwingt der Arm danach nach
const TURN_SECONDS: float = 0.2  ## so lange braucht er, um sich ganz umzudrehen
const REST_STEPS: int = 6  ## wer steht oder abbaut, rechnet nur jeden so vielten Schritt
const UNSEEN_STEPS: int = 2  ## ... wer nicht zu sehen ist, jeden so vielten (Teiler von REST_STEPS)
const UNSEEN_DISTANCE: float = 60.0  ## so viele Blöcke von der Kamera weg sieht man den Unterschied auch nicht
const CAMERA_CLOSE: float = 2.0  ## ist die Kamera so nah an ihm, rechnet er immer jeden Schritt (sie könnte gleich in ihm stecken)

var group: int = 0  ## Gruppe (1 bis 9), als die der Spieler ihn sich gemerkt hat; 0 = keine
var home: Variant = null  ## fester Platz (Vector3) einer Wache; null = hat er nicht, siehe _place

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _wait_left: float = 0.0
var _leader: Node3D  ## wem er folgt
var _work_center: Vector3  ## Mittelpunkt für die Arbeitssuche, wenn ihm eine Stelle befohlen wurde
var _has_work_center: bool = false
var _site: Building  ## woran er baut oder repariert
var _sight_blocked: bool = false  ## Schütze: ein Block ist in der Schussbahn, er muss näher heran
var _stays_up: bool = false  ## ... doch am Rand der Mauer, auf der er steht, sieht er sein Ziel: Er springt nicht hinunter
var _siege: Node3D  ## das Gebäude, an dem er war, bevor er sich wehrte; null = keins
var _after_attack: State = State.IDLE  ## was er nach dem Kampf wieder tut
var _post: Variant = null  ## sein Platz (Vector3), siehe _place; null = er hat seit dem letzten Befehl noch keinen
var _chases: bool = false  ## er greift von selbst jemanden an: Dann läuft er ihm nicht beliebig weit nach und kommt danach zurück
var _march: Variant = null  ## Vorrücken: bis dorthin (Vector3) greift er an, was er sieht; null = er geht nur hin
var _attack_left: float = 0.0  ## Sekunden bis zum nächsten Schlag
var _since_fight: float = 0.0  ## Sekunden seit dem letzten Treffer oder eigenen Schlag
var _scan_left: float = 0.0
var _ordered: bool = false  ## hat einen Befehl des Spielers: entscheidet nicht selbst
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
	elif can_fight() and building_site() != null and Combat.nearest([attacker], global_position, _sight, _min_range) != null:
		_engage(attacker)  # wer baut, hält keine Ausschau: Er wehrt sich und baut danach weiter
	elif can_fight() and foe() is Building and not attacker is Building and Combat.nearest([attacker], global_position, _sight, _min_range) != null:
		var siege: Node3D = _foe  # genauso, wer auf ein Haus einschlägt. Gegen einen Turm geht AiVillage vor
		_engage(attacker)
		_siege = siege
	elif village != null and _is_on_guard():
		_call_for_help(attacker)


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


## Baustelle, an der er gerade baut oder zu der er unterwegs ist; sonst null.
func building_site() -> Building:
	var busy: bool = _state == State.BUILD or (_state == State.MINE and _resume == State.BUILD)
	return _site if busy and is_instance_valid(_site) else null


## Ein Befehl des Spielers: ab jetzt entscheidet er nicht mehr selbst.
func _take_order() -> void:
	_ordered = true
	_march = null
	_post = null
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


## Umkehren: Dort ist ab jetzt sein Platz. Unterwegs wehrt er sich nur.
func order_return(point: Vector3) -> void:
	order_move(point)
	_post = _goal


## Hingehen und bauen oder reparieren, bis dort nichts mehr zu tun ist; danach zurück an die eigene Arbeit. Wer bis dahin nur folgen oder
## irgendwo warten sollte, ist dann wieder frei.
func order_build(site: Building) -> void:
	_ordered = _ordered and _has_work_center
	_march = null
	_post = null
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


## Läuft sie gerade jemandem hinterher, den sie nicht erreicht?
func is_chasing() -> bool:
	return foe() != null and _distance_to_foe(global_position, Combat.box_of(_foe)) > _attack_range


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
	_chases = false
	_after_attack = afterwards
	_start_walk(State.ATTACK)


## Von selbst angreifen.
func _engage(target: Node3D) -> void:
	_place()  # merken, ehe er losläuft: Vielleicht hatte er noch keinen
	_attack(target, State.IDLE if _is_returning() else _task())
	_chases = not target is Building


## Was er zu tun hat, auch solange er dafür ein Hindernis wegräumt oder kämpft.
func _task() -> State:
	var state: State = _resume if _state == State.MINE else _state
	return _after_attack if state == State.ATTACK else state


## Wo er hingehört: wer folgt, zur Figur, eine Wache auf ihren festen Platz, alle anderen dorthin, wo sie zuletzt bereitstanden. Wer vorrückt oder
## ein Haus angreift, war dort, wo er seinem Ziel bisher am nächsten kam: So zieht ihn auch einer nach dem anderen nicht Stück für Stück davon.
func _place() -> Vector3:
	if _task() == State.FOLLOW and is_instance_valid(_leader):
		return _leader.global_position
	var house: Node3D = _siege if Combat.is_alive(_siege) else foe()
	var goal: Variant = Combat.box_of(house).get_center() if house is Building else _march
	if home != null:
		_post = home
	elif _post == null or (goal != null and global_position.distance_to(goal) < (_post as Vector3).distance_to(goal)):
		_post = global_position
	return _post


## Läuft ihm jemand weg, lässt er ihn irgendwann laufen: Sonst stünde er am Ende allein vor dem Dorf des Gegners.
func _lets_go() -> bool:
	if not _chases or global_position.distance_to(_place()) <= CHASE * _sight:
		return false
	_end_fight()
	return true


## Der Gegner ist besiegt oder über alle Berge: Er macht weiter, wo er war. Wer nur bereitstand, geht auf seinen Platz zurück.
func _end_fight() -> void:
	if Combat.is_alive(_siege):
		_attack(_siege, _after_attack)
		return
	var next: State = _after_attack
	if next == State.IDLE and _chases:
		next = State.MOVE
		_goal = _place()
	elif next == State.MOVE:
		_goal = _march
	elif next == State.BUILD and is_instance_valid(_site):
		_goal = _site.get_aabb().get_center()
	_foe = null
	_start_walk(next)


## Kehrt er gerade auf seinen Platz zurück?
func _is_returning() -> bool:
	return _state == State.MOVE and _march == null and _post != null


## Steht er bereit, folgt er oder rückt er vor? Dann greift er von selbst an.
func _is_on_guard() -> bool:
	return _state == State.IDLE or _state == State.FOLLOW or (_state == State.MOVE and _march != null) or _is_returning()


## Getroffen, ehe er jemanden sah: Er und alle, die bei ihm bereitstehen, gehen auf den Schützen los, auch wenn der weiter weg steht, als
## sie sehen. Sonst fiele ein ganzer Trupp, ohne sich zu rühren: MG und Rakete schießen weiter, als die meisten sehen.
func _call_for_help(attacker: Node3D) -> void:
	for node: Node3D in village.units:
		var mate := node as Unit
		if mate != null and mate.can_fight() and mate._is_on_guard() and mate.global_position.distance_to(global_position) <= _sight \
				and Combat.nearest([attacker], mate.global_position, INF, mate._min_range) != null:
			mate._engage(attacker)


## Ausschau halten: Wer bereitsteht, folgt oder vorrückt, greift das Nächste in Sichtweite an. Wer ein Gebäude angreift, wendet sich
## zuerst Kämpfern zu und macht danach dort weiter: Sonst brächte ein einziger Verteidiger den ganzen Trupp um.
## Für die Angreifer des Gegner-Volks (raid) entscheidet AiVillage. Kommt einem Raketenschützen sein Ziel zu nah, nimmt er das nächste
## weiter weg. Ist da keins, wartet er. Wer zu weit von seinem Platz weg ist, bleibt unbehelligt, sonst liefe er einem Flüchtenden gleich wieder nach.
func _look_out() -> void:
	var siege: Node3D = null
	var targets: Array[Node3D] = []
	if _is_on_guard():
		targets = Combat.targets_of(village.enemies, not village.spares_houses)
	elif foe() is Building and not self in village.raid:
		siege = _foe
		targets = Combat.targets_of(village.enemies, false).filter(func(target: Node3D) -> bool:
			return not target is Unit or (target as Unit).can_fight())
	elif foe() != null and not _is_far_enough(_foe):
		siege = _siege
		targets = Combat.targets_of(village.enemies)
	else:
		return
	var place: Vector3 = _place()
	if global_position.distance_to(place) > (CHASE - 1.0) * _sight:  # näher daran liegt alles, was er sieht, noch diesseits der Grenze
		targets = targets.filter(func(target: Node3D) -> bool: return Combat.distance_to_box(place, Combat.box_of(target)) <= CHASE * _sight)
	var found: Node3D = Combat.nearest(targets, global_position, _sight, _min_range)
	if found != null:
		_engage(found)
		_siege = siege


## Steht das Ziel weit genug weg, um es zu treffen ("min_range")?
func _is_far_enough(target: Node3D) -> bool:
	return _min_range <= 0.0 or Combat.nearest([target], global_position, INF, _min_range) != null


## Abstand zum Ziel von point (Füße) aus. Für Werfer zählt nur die Entfernung am Boden: Sonst wäre man auf einem Turm oder
## in einer tiefen Grube vor dem Anführer sicher und könnte sein Lager in Ruhe zerschießen. Genauso, wer auf ein Haus einschlägt:
## Sonst wäre ein Wachturm auf drei Blöcken Erde für Keulen und Schwerter unerreichbar.
func _distance_to_foe(point: Vector3, box: AABB) -> float:
	var from: Vector3 = point + Vector3(0.0, BODY_HEIGHT / 2.0, 0.0)
	if _throws or (_foe is Building and _ranged.is_empty()):
		from.y = clampf(from.y, box.position.y, box.end.y)
	return Combat.distance_to_box(from, box)


## Er steht über seinem Ziel (_goal) und sieht es nicht: Von welchem Feld gleicher Höhe aus träfe er es? Dorthin tritt er (_spot), statt
## hinunterzuspringen. Sind alle solchen Felder besetzt, wartet er, bis eins frei wird. false = es gibt keins, er muss hinunter.
func _step_to_edge(box: AABB) -> bool:
	var hits := func(point: Vector3) -> bool: return point.y > global_position.y - 0.5 and _distance_to_foe(point, box) <= _attack_range \
		and Combat.clear_eye(_world, point, EYE_HEIGHT, _goal) != null
	_spot = free_spot(global_position, _world.is_solid, standing_columns(village.all_units(), self, null, global_position, 4.0), hits)
	_spot_time = 0.0
	return _spot != null or free_spot(global_position, _world.is_solid, {}, hits) != null


func order_follow(leader: Node3D) -> void:
	_take_order()
	_leader = leader
	_start_walk(State.FOLLOW)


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
			if Combat.soldier_near(village.enemies, global_position, float(village.planner.config.get("flee_radius", 10.0))):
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
				_end_fight()
			else:
				var box: AABB = Combat.box_of(_foe)
				_goal = box.get_center()
				var eye: Vector3 = global_position + Vector3.UP * EYE_HEIGHT
				var in_range: bool = _distance_to_foe(global_position, box) <= _attack_range
				# Gerät er beim Umgehen aus der Reichweite, bleibt die Bahn verdeckt: sonst kehrte er vor langen Mauern sofort wieder um.
				# Werfer treffen wie Nahkämpfer auch durch Wände: Sonst schützten ein paar Blöcke Erde ganz vor dem Anführer.
				var blocked: bool = (in_range or _sight_blocked) and not _ranged.is_empty() and not _throws
				# Wer verdeckt steht, sieht erst beim nächsten Ausschauen wieder nach: In jedem Bild wäre das zu viel Arbeit.
				if blocked and (not _sight_blocked or _scan_left == SCAN_SECONDS):
					var clear: Variant = Combat.clear_eye(_world, global_position, EYE_HEIGHT, _goal)
					blocked = clear == null
					eye = eye if blocked else clear
					_stays_up = blocked and _goal.y < global_position.y - 1.0 and _step_to_edge(box)
				if blocked != _sight_blocked:
					_sight_blocked = blocked
					_path_planned = false  # das Ziel des Wegs ändert sich: bis auf Schussweite oder ganz heran
				if not in_range or (blocked and not _stays_up):
					if not _lets_go():
						_walk(delta)
					if _throws:
						_attack_left = maxf(_attack_left, THROW_SECONDS)  # ausholen kann er erst, wenn er steht
				else:
					_make_room(delta, func(point: Vector3) -> bool:
						var far: float = _distance_to_foe(point, box)
						return far > BODY_RADIUS and far <= _attack_range - 0.1)  # nicht in ihn hinein
					face(_goal)
					if not blocked and _attack_left <= 0.0 and absf(angle_difference(rotation.y, _heading)) < PI / 6.0 and _is_far_enough(_foe):  # erst hindrehen
						_attack_left = _stat("attack_cooldown", _attack_cooldown)
						_since_fight = 0.0
						if _ranged.is_empty():
							Sounds.at(String(_data.get("strike", "strike")), eye)
							_foe.call("take_damage", _stat("damage", _damage), self)
							if _figure != null:
								_figure.slash()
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
			_state == State.MINE or _state == State.BUILD, attacking, armed, _figure.lift(is_on_floor(), velocity.y),
			_throws or _attack_left > _stat("attack_cooldown", _attack_cooldown) - Figure.FOLLOW or _attack_left > 0.0 and _attack_left < Figure.OVERHEAD))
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


## Arbeit suchen und Blöcke abbauen: Das kann erst der Villager.
func _find_work() -> void:
	pass


func _mine(_delta: float) -> void:
	pass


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
	if _state == State.MOVE and distance < MOVE_ARRIVE:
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
		_post = null
	elif _state == State.ATTACK and _chases and _distance_to_foe(global_position, Combat.box_of(_foe)) > _sight:
		_end_fight()  # er steht z. B. auf einer Mauer, und der andere ist längst fort
	elif _state == State.FOLLOW or _state == State.BUILD or _state == State.ATTACK or _state == State.FLEE:
		_start_walk(_state)  # Befehl nicht vergessen: weiter versuchen


func _can_reach(cell: Vector3i, point: Vector3 = global_position) -> bool:
	var eye: Vector3 = point + Vector3(0.0, 1.5, 0.0)
	return eye.distance_to(Vector3(cell) + Vector3(0.5, 0.5, 0.5)) <= _reach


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
