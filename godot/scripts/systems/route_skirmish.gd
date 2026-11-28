extends Node
## Route skirmishes: small optional fights on the transition routes that had no action. Each fires once
## per save, the first time Vesk walks onto its route, and is short:
##   lantern   Lantern Bridge (plaza -> terrace): a pair of Tin Hornets swoop in over the lanterns
##   gangway   Freight Gangway (plaza -> docks): two Scrap Rollers drop in further along the deck
##   cableway  Cableway station (gallery -> mast): a Plated Roller guards the station deck
## They never block the path (no barricades, nothing to clear before moving on): walk away and the
## leftovers break off and fizzle once Vesk is well clear. A skirmish is skipped when its area's story
## zone is already complete, while a story fight is running, and with --no-bots, traversal tests,
## enemy tests or `--no-route-skirmish`. Beating one shows a "SKIRMISH CLEAR" stamp (fight_reward.gd).
## `--skirmish-log` prints what happens; `--skirmish-test` also knocks the bots out 4 s in (flow test,
## e.g. with --at=lantern / --at=gangway / --at=cableway) and quits after the stamp.

## id, island (route rect in Game.level.islands), height key, story zone that makes it moot, bots, spawn
## points along the route (0..1 from the rect's west/south end), the stamp title
const SPOTS := [
	{ id = "lantern", island = "plaza_bridge_west", y = 0.0, after = "terrace", bots = ["hornet", "hornet"], at = [0.3, 0.7], title = "BRIDGE SKIRMISH CLEAR" },
	{ id = "gangway", island = "pier_gangway", y = 0.0, after = "docks", bots = ["roller", "roller"], at = [0.55, 0.8], title = "GANGWAY SKIRMISH CLEAR" },
	{ id = "cableway", island = "mast_cable_station", y = 6.6, after = "mast", bots = ["plated"], at = [0.5], title = "STATION SKIRMISH CLEAR" },
]
const LEAVE_R := 45.0

var off := false
var log_on := OS.get_cmdline_user_args().has("--skirmish-log")
var active: Dictionary = {}     # the running skirmish: spot + bots
var check_t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a in ["--no-route-skirmish", "--no-bots"] or a.begins_with("--traverse") or a.begins_with("--enemy-test"): off = true
	if off: set_process(false)

func _done(id: String) -> bool:
	var d = Game.data.get("skirmishes", {})
	return d is Dictionary and d.get(id, false)

func _mark(id: String) -> void:
	var d = Game.data.get("skirmishes", {})
	if not (d is Dictionary): d = {}
	d[id] = true; Game.data["skirmishes"] = d

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or Game.level == null or Game.input_locked: return
	if not active.is_empty(): _tick_active(pl); return
	check_t -= dt
	if check_t > 0.0: return
	check_t = 0.25
	var st: Node = Game.story
	if st and st.get("active"): return          # never on top of a story fight
	var p := pl.global_position
	for s in SPOTS:
		if _done(s.id): continue
		var r: Rect2 = Game.level.islands.get(s.island, Rect2())
		if r.size.x <= 0.0: continue
		if not r.grow(-0.5).has_point(Vector2(p.x, p.z)) or absf(p.y - float(s.y)) > 3.0: continue
		_mark(s.id)
		if Game.is_complete(s.after): continue     # the area is done: the route stays quiet
		_start(s, r, p)
		return

func _start(s: Dictionary, r: Rect2, p: Vector3) -> void:
	var along_x := r.size.x >= r.size.y
	var bots: Array = []
	# spawn ahead of Vesk along the route (the far end from where he came on), in view
	var from_low := (p.x - r.position.x < r.size.x * 0.5) if along_x else (p.z - r.position.y < r.size.y * 0.5)
	for i in s.bots.size():
		var u: float = s.at[i] if from_low else 1.0 - float(s.at[i])
		var q := Vector2(lerpf(r.position.x, r.end.x, u), r.get_center().y + (i - 0.5) * 2.0) if along_x \
			else Vector2(r.get_center().x + (i - 0.5) * 2.0, lerpf(r.position.y, r.end.y, u))
		if r.size.x < 12.0 and r.size.y < 12.0: q = r.get_center() + Vector2(1.5, 0)   # the small station deck
		var b: Node3D = Game.main.spawn_bot(s.bots[i], Vector3(q.x, float(s.y), q.y), r.grow(-0.4))
		if b: bots.append(b)
	active = { spot = s, bots = bots, rect = r }
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr and fr.has_method("begin_fight"): fr.begin_fight()
	if randf() < 0.7: Snd.bark("dodger", "spawn")
	if log_on: print("[skirmish] %s started: %s" % [s.id, s.bots])
	if OS.get_cmdline_user_args().has("--skirmish-test"):
		get_tree().create_timer(4.0).timeout.connect(func():
			for b in bots: if is_instance_valid(b) and not b.dead: b.die(false))

func _tick_active(pl: Node3D) -> void:
	var bots: Array = (active.bots as Array).filter(func(b): return is_instance_valid(b) and not b.dead)
	active.bots = bots
	var s: Dictionary = active.spot
	if bots.is_empty():
		var fr: Node = Game.main.get_node_or_null("FightReward")
		if fr and fr.has_method("finish_fight"): fr.finish_fight(s.title)
		if log_on: print("[skirmish] %s cleared" % s.id)
		if OS.get_cmdline_user_args().has("--skirmish-test"): get_tree().create_timer(4.0).timeout.connect(get_tree().quit)
		active = {}
		return
	# Vesk moved on (or a story fight started): the leftovers break off and fizzle out
	var r: Rect2 = active.rect
	var far := Vector2(pl.global_position.x, pl.global_position.z).distance_to(r.get_center()) > LEAVE_R + r.size.length() * 0.5
	var st: Node = Game.story
	if far or (st and st.get("active")):
		for b in bots: b.die(true)
		if log_on: print("[skirmish] %s abandoned" % s.id)
		var fr: Node = Game.main.get_node_or_null("FightReward")
		if fr: fr.set("in_fight", false)
		active = {}
