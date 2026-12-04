extends Node
## Combat mix probe (`--combat-probe`, combat24 pass). Watches a fight (an --enemy-test run, the story, or play)
## and prints "[c24]" summary lines when the game quits:
##   src    per damage source (bolt, lance, pellet, punch, bomb, airburst, seeker, hive_lock, arc, wrench, finisher,
##          slam, stomp, parry, other; combat.src says which): hits, damage, kills (finishing blows)
##   kind   per bot type: kills, mean time-to-kill from its first hit, mean hits per kill, mean time from first
##          seen, and the share of kills where both the wrench (any melee) and a blaster hit it ("mixed")
##   input  fire held (s) per weapon, presses of fire / melee / dash / jump, weapon switches, secondaries used
##          (vents, punches, airbursts, locked volleys), slams, parries, close calls, combo finishers
##   stiff  wrench presses that never swung (dropped) and the mean press-to-swing delay; fire held with no bot
##          near the crosshair (s); hull lost
## Costs nothing unless the flag is given.

var on := OS.get_cmdline_user_args().has("--combat-probe")
var src := {}            # name -> { hits, dmg, kills }
var kinds := {}          # kind -> { kills, ttk, hits, life, mixed }
var bots := {}           # instance id -> { kind, seen, first, hits, fam: {} }
var fire_t := {}         # weapon -> seconds held
var presses := { fire = 0, melee = 0, dash = 0, jump = 0 }
var switches := 0
var slams := 0
var parries := 0
var close_calls := 0
var finishers := 0
var swings := 0
var melee_wait: Array = []     # press times still waiting for a swing
var melee_delay := 0.0
var melee_delays := 0
var dropped := 0
var idle_fire := 0.0
var t := 0.0
var prev_mt := 0.0
var prev_slam := 0

func _ready() -> void:
	if not on: set_physics_process(false); return
	Game.bot_hit.connect(_on_hit)
	Game.bot_killed.connect(_on_kill)
	Game.slam_landed.connect(func(_h): slams += 1)
	Game.shot_parried.connect(func(): parries += 1)
	Game.close_call.connect(func(): close_calls += 1)
	if Game.combat: Game.combat.weapon_changed.connect(func(_id): switches += 1)

func _fam(s: String) -> String:
	return "melee" if s in ["wrench", "finisher", "slam", "stomp"] else ("other" if s in ["other", "parry"] else "gun")

func _on_hit(b: Node, amt: float) -> void:
	var s: String = Game.combat.src if Game.combat and Game.combat.src != "" else "other"
	var e: Dictionary = src.get(s, { hits = 0, dmg = 0.0, kills = 0 }); src[s] = e
	e.hits += 1; e.dmg += amt
	var r := _bot(b)
	if r.is_empty(): return
	if r.first < 0.0: r.first = t
	r.hits += 1; r.fam[_fam(s)] = true; r.last = s

func _bot(b: Node) -> Dictionary:
	if b == null or not is_instance_valid(b): return {}
	var id := b.get_instance_id()
	if not bots.has(id):
		var k: String = b.kind() if b.has_method("kind") else ("boss" if b.is_in_group("boss") else "?")
		if b.get("plated") == true: k = "plated"
		bots[id] = { kind = k, seen = t, first = -1.0, hits = 0, fam = {}, last = "" }
	return bots[id]

func _on_kill(b: Node, _p: Vector3, _k: String) -> void:
	var r := _bot(b)
	if r.is_empty(): return
	var s: String = Game.combat.src if Game.combat and Game.combat.src != "" else String(r.last if r.last != "" else "other")
	var e: Dictionary = src.get(s, { hits = 0, dmg = 0.0, kills = 0 }); src[s] = e
	e.kills += 1
	var k: Dictionary = kinds.get(r.kind, { kills = 0, ttk = 0.0, hits = 0, life = 0.0, mixed = 0 }); kinds[r.kind] = k
	k.kills += 1; k.ttk += t - (r.first if r.first >= 0.0 else t); k.hits += r.hits; k.life += t - r.seen
	if r.fam.has("melee") and r.fam.has("gun"): k.mixed += 1

func _physics_process(dt: float) -> void:
	t += dt
	for b in get_tree().get_nodes_in_group("bots"): if not b.dead: _bot(b)
	var c = Game.combat
	var p = Game.player
	if c == null or p == null or Game.input_locked: return
	for a in presses: if Input.is_action_just_pressed(a): presses[a] += 1
	if Input.is_action_pressed("fire"):
		fire_t[c.current] = float(fire_t.get(c.current, 0.0)) + dt
		var cam: Node = Game.cam
		var near := false
		if cam and cam.has_method("aim_dir"):
			var from: Vector3 = cam.camera.global_position
			for b in get_tree().get_nodes_in_group("bots"):
				if b.dead: continue
				if cam.aim_dir().angle_to((b.center() as Vector3) - from) < 0.2: near = true; break
		if not near: idle_fire += dt
	# the wrench: presses, swings, the delay between, presses that never swung
	if Input.is_action_just_pressed("melee"): melee_wait.append(t)
	var swung: bool = p.melee_t > prev_mt + 0.05
	var slammed: bool = p.slam == 1 and prev_slam == 0
	prev_mt = p.melee_t; prev_slam = p.slam
	if swung or slammed:
		swings += 1
		if p.combo == 3 and swung: finishers += 1
		if not melee_wait.is_empty():
			melee_delay += t - float(melee_wait[0]); melee_delays += 1
		melee_wait.clear()
	while not melee_wait.is_empty() and t - float(melee_wait[0]) > 0.6:
		melee_wait.pop_front(); dropped += 1

func _exit_tree() -> void:
	if not on: return
	var c = Game.combat
	var keys := src.keys(); keys.sort_custom(func(a, b): return src[a].dmg > src[b].dmg)
	var tot := 0.0
	for s in keys: tot += src[s].dmg
	for s in keys:
		var e: Dictionary = src[s]
		print("[c24] src %-9s hits %4d dmg %6.1f (%4.1f%%) kills %3d" % [s, e.hits, e.dmg, 100.0 * e.dmg / maxf(tot, 0.01), e.kills])
	for k in kinds:
		var e: Dictionary = kinds[k]
		var n := maxf(1.0, e.kills)
		print("[c24] kind %-11s kills %3d ttk %5.2f s hits/kill %4.1f life %5.1f s mixed %3d%%" % [k, e.kills, e.ttk / n, e.hits / n, e.life / n, int(100.0 * e.mixed / n)])
	var ft := ""
	for w in fire_t: ft += "%s %.1f " % [w, fire_t[w]]
	ft += "| shots %s " % (c.fired if c else {})
	print("[c24] input t %.1f fire_held { %s} presses %s switches %d vents %d punches %d airbursts %d locked %d slams %d parries %d close_calls %d finishers %d swings %d" % [
		t, ft, presses, switches, c.vents if c else 0, c.punches if c else 0, c.airbursts if c else 0, c.locked_volleys if c else 0,
		slams, parries, close_calls, finishers, swings])
	var extra := ""
	if ResourceLoader.exists("res://scripts/combat24.gd"): extra = " | c24 " + str(load("res://scripts/combat24.gd").stats)
	if ResourceLoader.exists("res://scripts/weapons25.gd"): extra += " | w25 " + str(load("res://scripts/weapons25.gd").stats)
	print("[c24] stiff melee dropped %d press->swing %.3f s | fire with nothing near the crosshair %.1f s | hull lost %d%s" % [
		dropped, melee_delay / maxf(1.0, melee_delays), idle_fire, c.dmg_taken if c else 0, extra])
