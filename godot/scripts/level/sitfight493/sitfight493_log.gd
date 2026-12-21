extends Node
## sitfight493 logger (`--sitfight493-log`, prints; `--sitfight493-each` also prints every seated sample near a fight).
## At 5 Hz, every crowd person on a seat or a wall (sitlean373, p.sl) is checked against the fight around them:
##   FIGHT    a live bot within NEAR_BOT m (same height band), a blast in the last 4 s within NEAR_BOT m, or a fight
##            running (crowd.d105) with Vesk within FIGHT_R m of them
## Counts: seated samples while FIGHT (SEATED_FIGHT, people-seconds x5), people seen seated in a fight, stand-ups
## (sl.ph "out") started while FIGHT, and the reasons the yield did not fire (state, sl.ph, danger_at).
## The stand-up itself: the body (its model node) per frame while getting up; a jump over SNAP m in one frame is a SNAP.
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
const U := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const NEAR_BOT := 15.0
const FIGHT_R := 24.0
const SNAP := 0.25
var t := 0.0
var tick := 0.0
var secs := 0.0
var each := OS.get_cmdline_user_args().has("--sitfight493-each")
var k := { SEATED_FIGHT = 0, SAMPLES = 0, UPS_FIGHT = 0, SNAP = 0, SNAP_MAX = 0.0 }
var dist_fight := {}        # while a fight runs: seated samples by distance from Vesk
var why := {}                 # reason -> samples
var people := {}              # person id -> true (seen seated in a fight)
var last_m := {}              # person id -> body position last frame (only while standing up)
var first_t := -1.0
var last_t := -1.0
var crowd: Node

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--sitfight493-secs="): secs = a.substr(19).to_float()

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	if secs > 0.0 and t > secs: get_tree().quit(); return
	if crowd == null or not is_instance_valid(crowd):
		crowd = U.find_crowd(get_tree())
		if crowd == null: return
	if SL.inst == null: return
	_snaps()
	tick -= dt
	if tick > 0.0: return
	tick = 0.2
	if each and int(t * 5.0) % 25 == 0:
		var ns := 0
		var near_b := 1e9
		var pl: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
		for p in crowd.people:
			if p.has("sl"):
				ns += 1
				for b in crowd.bots: near_b = minf(near_b, (b as Vector3).distance_to(p.pos))
		print("[sitfight493] status %.0f s vesk (%.0f, %.0f, %.0f) bots %d d105 %s seated %d nearest bot to a sitter %.0f m zone %s" % [t, pl.x, pl.y, pl.z, crowd.bots.size(), "on" if not crowd.d105.is_empty() else "off", ns, near_b, str(Game.story.index) if Game.story else "-"])
	for p in crowd.people:
		if not p.has("sl"): continue
		var sl: Dictionary = p.sl
		if not p.get("active", true): continue
		k.SAMPLES += 1
		if not crowd.d105.is_empty() and Game.player and sl.ph != "out":
			# while any fight runs: how far from Vesk (the fight's centre) the seated are, 10 m buckets
			var dvk: float = Vector2(Game.player.global_position.x - p.pos.x, Game.player.global_position.z - p.pos.z).length()
			var bk := "%d-%d m" % [int(dvk / 10.0) * 10, int(dvk / 10.0) * 10 + 10]
			dist_fight[bk] = int(dist_fight.get(bk, 0)) + 1
		var f := _fight(p.pos)
		if f == "": continue
		var id: int = int(p.node.get_instance_id())
		if sl.ph == "out":
			if not people.has(-id): people[-id] = true; k.UPS_FIGHT += 1
			continue
		k.SEATED_FIGHT += 1
		if first_t < 0.0: first_t = t
		last_t = t
		people[id] = true
		var dz := D364.danger_at(crowd, p.pos)
		var r := "%s state=%s ph=%s u371_on=%s lib=%s calm=%s danger=%s" % [f, p.state, sl.ph, str(p.get("u371_on", "-")), str(p.get("lib", "-")), str(crowd.calm), "yes" if dz != Vector3.INF else "no"]
		why[r] = int(why.get(r, 0)) + 1
		if each: print("[sitfight493] seated %.1f s at (%.1f, %.1f, %.1f) %s anim=%s" % [t, p.pos.x, p.pos.y, p.pos.z, r, p.get("anim", "")])

## what fight is near this spot ("" none)
func _fight(pos: Vector3) -> String:
	for b in crowd.bots:
		var bv: Vector3 = b
		if absf(bv.y - pos.y) < 6.0 and Vector2(bv.x - pos.x, bv.z - pos.z).length() < NEAR_BOT: return "bot"
	var dd: Dictionary = crowd.d105
	if not dd.is_empty() and Game.player:
		var pl: Vector3 = Game.player.global_position
		if absf(pl.y - pos.y) < 6.0 and Vector2(pl.x - pos.x, pl.z - pos.z).length() < FIGHT_R: return "fight"
	return ""

func _snaps() -> void:
	# people getting up, and for 0.5 s after the seat lets go of them (clear() puts the body back on its holder)
	for p in crowd.people:
		if not p.has("sl") or p.sl.ph != "out": continue
		var id: int = int(p.node.get_instance_id())
		if not last_m.has(id) and is_instance_valid(p.sl.m): last_m[id] = [(p.sl.m as Node3D).get_instance_id(), (p.sl.m as Node3D).global_position, 0.5]
	for id in last_m.keys():
		var e: Array = last_m[id]
		var m := instance_from_id(int(e[0])) as Node3D
		var pn := instance_from_id(int(id)) as Node3D
		if m == null or pn == null: last_m.erase(id); continue
		var mp := m.global_position
		var d: float = (e[1] as Vector3).distance_to(mp)
		var moved: float = 0.0
		if e.size() > 3: moved = (e[3] as Vector3).distance_to(pn.global_position)   # the holder's own walk is not a snap
		d = maxf(0.0, d - moved)
		k.SNAP_MAX = maxf(k.SNAP_MAX, d)
		if d > SNAP:
			k.SNAP += 1
			print("[sitfight493] SNAP %.2f m at %.1f s (%.1f, %.1f, %.1f)" % [d, t, mp.x, mp.y, mp.z])
		e[1] = mp
		if e.size() > 3: e[3] = pn.global_position
		else: e.append(pn.global_position)
		var still_up := false
		for q in crowd.people:
			if int(q.node.get_instance_id()) == int(id): still_up = q.has("sl"); break
		if not still_up:
			e[2] = float(e[2]) - get_process_delta_time()
			if float(e[2]) <= 0.0: last_m.erase(id)

func _exit_tree() -> void:
	var n := 0
	for id in people.keys(): if int(id) > 0: n += 1
	print("[sitfight493] SEATED_FIGHT %d samples (%.1f people-s) of %d seated samples, %d people, first %.0f s last %.0f s, stand-ups in a fight %d, SNAP %d (max %.2f m/frame)" % [k.SEATED_FIGHT, k.SEATED_FIGHT * 0.2, k.SAMPLES, n, first_t, last_t, k.UPS_FIGHT, k.SNAP, k.SNAP_MAX])
	var rows: Array = []
	for r in why.keys(): rows.append([int(why[r]), r])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var ks: Array = dist_fight.keys(); ks.sort_custom(func(a, b): return int(String(a).get_slice("-", 0)) < int(String(b).get_slice("-", 0)))
	print("[sitfight493] seated while a fight runs, by distance from Vesk: %s" % ", ".join(ks.map(func(x): return "%s %d" % [x, dist_fight[x]])))
	for r in rows.slice(0, 12): print("[sitfight493] why %d %s" % [r[0], r[1]])
