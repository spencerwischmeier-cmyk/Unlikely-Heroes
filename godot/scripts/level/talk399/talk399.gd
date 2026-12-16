extends Node
## talk399 (`--no-talk399`): people talking together look like they're talking.
##
## The chat groups of level 1: life43's four chat spots (plaza, turbines), the life48 terrace pair and the crews that step
## out once a zone is cleared (life70 / life102). What the logger (talk399_log.gd) found, and what this does:
##  - HEADS    partners never looked at each other (0 % of the time): life107's gaze picks Vesk (within 8.5 m, 80 % of picks),
##             a fight, or a look about. Now a chatter not looking at anything else looks at the one talking (the speaker
##             at the listener, now and then looking about). Vesk past GLANCE_R gets a glance of about a second, then a
##             rest of 4-9 s back on the partner; within GLANCE_R life107 / closeup392 look at him as before.
##  - TURNS    both partners gestured at once (up to all of the gesture time) and nodded at random. Now each group has a
##             speaker, swapped every 2.5-6 s: the speaker's hand gesture comes early in the turn and the listener's waits;
##             the listener nods soon after the turn starts, the speaker seldom. Gestures and nods are life107's own.
##  - CLIPS    the terrace goat played "shout" without a break, and life43's chatters switched among idle / look / wave at
##             random (waving at nobody). The life48-family shouter shouts only on its own turns; life43 chatters stand in
##             idle (look now and then while listening). Greetings, cheers and ducks (life77, life48's own greet,
##             cower) still win.
##  - LOCK     two partners could play the same clip in step: the second is moved half a clip along.
##  - MURMUR   life43's pairs had no murmur (snd114 only knows the life48 family): the nearest calm pair within 12 m gets
##             snd114's murmur at its middle, on snd114's own timing (6-11 s, -14 dB).
## life107 also flags as chatters only the first life43 spot (the others are renamed "Life_chat2"...): every member found
## here gets its chat flag, so nods and gestures come to all of them.
## Runs after life107 (100) and closeup392 (101). Nothing moves anyone.

static var ON := not OS.get_cmdline_user_args().has("--no-talk399")
const LOG := preload("res://scripts/level/talk399/talk399_log.gd")
const L107 := preload("res://scripts/level/life107/life107.gd")
const L77 := preload("res://scripts/level/life77/life77.gd")

const ACT := 30.0           # m: groups looked after within this of Vesk
const GLANCE_R := 4.0       # m: closer than this, Vesk is looked at as life107 / closeup392 have it
const TALK := ["idle", "look", "shout", ""]

var l107: Node = null
var groups: Array = []      # {mem: [{r, n, it, src, base}], spk, turn, mid, key}
var scan_t := 0.0
var mur_t := 6.0
var cost := OS.get_cmdline_user_args().has("--talk399-cost")
var _us := 0; var _fr := 0; var _ct := 0.0
var stats := {groups = 0, turns = 0, desync = 0, murmurs = 0, redirect = 0, glances = 0}

func _ready() -> void:
	process_priority = 102

func _process(dt: float) -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec() if cost else 0
	_run(minf(dt, 0.1))
	if cost:
		_us += Time.get_ticks_usec() - t0; _fr += 1; _ct += dt
		if _ct >= 10.0:
			print("[talk399] cost %.1f us a frame (%d frames) %s" % [float(_us) / maxi(_fr, 1), _fr, stats])
			_us = 0; _fr = 0; _ct = 0.0

func _run(dt: float) -> void:
	if l107 == null or not is_instance_valid(l107):
		l107 = Game.level.get_node_or_null("Life107") if Game.level else null
		if l107 == null: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 2.0
		_scan(pp)
	var near_mid := Vector3.INF; var near_d := 12.0
	for g in groups:
		var gm: Vector3 = g.mid
		var gd := Vector2(gm.x - pp.x, gm.z - pp.z).length()
		if gd > ACT or not _alive(g): continue
		_step(g, pp, dt)
		if g.l43 and gd < near_d and _calm(g): near_d = gd; near_mid = gm
	_murmur(near_mid, pp, dt)

# ---------------------------------------------------------------- the groups
func _scan(pp: Vector3) -> void:
	var rig_of := {}
	for r in l107.rigs: if is_instance_valid(r.n): rig_of[r.n.get_instance_id()] = r
	var ch := LOG.chatters(get_tree())
	var old := {}
	for g in groups: old[g.key] = g
	var fresh: Array = []
	var used := {}
	for i in ch.size():
		if used.has(i): continue
		var n0: Node3D = ch[i][0]
		if Vector2(n0.global_position.x - pp.x, n0.global_position.z - pp.z).length() > ACT + 10.0: continue
		var mem: Array = [i]; used[i] = true
		var k := 0
		while k < mem.size():
			var a: Node3D = ch[mem[k]][0]
			for j in ch.size():
				if used.has(j): continue
				if (ch[j][0] as Node3D).global_position.distance_to(a.global_position) < 2.6: mem.append(j); used[j] = true
			k += 1
		if mem.size() < 2: continue
		var ids: Array = []
		for j in mem: ids.append((ch[j][0] as Node).get_instance_id())
		ids.sort()
		var key := str(ids)
		if old.has(key): fresh.append(old[key]); continue
		var g := {key = key, mem = [], spk = randi() % mem.size(), turn = randf_range(0.5, 3.0), mid = Vector3.ZERO, l43 = false, lock_t = randf_range(0.5, 2.0)}
		var mid := Vector3.ZERO
		for j in mem:
			var n: Node3D = ch[j][0]
			var c: Dictionary = n.get_meta("c77", {})
			var r = rig_of.get(n.get_instance_id())
			if r == null: continue
			r.chat = true                                  # nods and gestures (life107 missed the renamed life43 spots)
			var it = c.get("it")
			g.mem.append({r = r, n = n, it = it, src = String(ch[j][1]), base = String(it.get("base", "")) if it is Dictionary else "", cd = randf_range(0.0, 3.0), gl = 0.0})
			mid += n.global_position
			if String(ch[j][1]) == "l43": g.l43 = true
		if g.mem.size() < 2: continue
		g.mid = mid / g.mem.size()
		g.spk = g.spk % g.mem.size()
		fresh.append(g)
	groups = fresh
	stats.groups = groups.size()

func _alive(g: Dictionary) -> bool:
	for m in g.mem:
		if not is_instance_valid(m.n) or not (m.n as Node3D).is_visible_in_tree(): return false
	return true

## a member is chatting (not ducking, greeting, cheering or fleeing)
func _talking(m: Dictionary) -> bool:
	var r = m.r
	if r.moving: return false
	if m.it is Dictionary and L77.held(m.it): return false
	return TALK.has(String(r.clip))

func _calm(g: Dictionary) -> bool:
	for m in g.mem: if not _talking(m): return false
	return true

func _step(g: Dictionary, pp: Vector3, dt: float) -> void:
	var mem: Array = g.mem
	# ---- turns
	g.turn -= dt
	var swap: bool = g.turn <= 0.0
	if swap:
		g.spk = (g.spk + 1 + (randi() % maxi(mem.size() - 1, 1) if mem.size() > 2 else 0)) % mem.size()
		g.turn = randf_range(2.5, 6.0)
		stats.turns += 1
	for i in mem.size():
		var m: Dictionary = mem[i]
		var r = m.r
		var spk: bool = i == g.spk
		var talking := _talking(m)
		# clips: the shouter shouts on its own turns only; life43's chatters stand (no waves at nobody)
		if m.it is Dictionary and talking:
			var it: Dictionary = m.it
			if m.src.begins_with("l48fam"):
				if m.base == "shout": it.base = "shout" if spk and Vector2((m.n as Node3D).global_position.x - pp.x, (m.n as Node3D).global_position.z - pp.z).length() > GLANCE_R else "idle"   # (closeup392 fix-back: with Vesk right there the shouter breaks off and looks at him; a shout takes no head turn)
			elif m.src == "l43":
				it.t = 99.0                                   # life43's own random pick waits
				var want := "idle"
				if not spk and String(it.get("clip", "")) == "look": want = "look"
				if swap and not spk and randf() < 0.3: want = "look"
				if String(it.get("clip", "")) != want and swap or String(it.get("clip", "")) == "wave":
					var lv: Node = (m.n as Node).get_parent().get_parent()
					if lv and lv.has_method("_clip"): lv._clip(it, want, 1.0)
		elif m.it is Dictionary and m.src == "l43" and float((m.it as Dictionary).get("t", 0.0)) > 90.0:
			(m.it as Dictionary).t = randf_range(0.5, 2.0)    # hand life43 its timer back
		if not spk: r.gest_t = maxf(float(r.gest_t), 0.6)       # the listener's hands wait (whatever it is doing)
		if not talking: continue
		# ---- gestures and nods (life107's own timers)
		if swap:
			m.about = spk and randf() < 0.25
			if spk:
				if float(r.gest_t) > 1.2: r.gest_t = randf_range(0.2, 1.0)
				r.nod_t = maxf(float(r.nod_t), 3.0)
			else:
				r.nod_t = randf_range(0.6, 1.8)
		# ---- the head: on the one talking (or, for the speaker, the listener), Vesk far off only as a glance
		m.cd = float(m.cd) - dt
		var other: Dictionary = mem[g.spk] if not spk else mem[(i + 1) % mem.size()]
		var ohead: Vector3 = (other.n as Node3D).global_position + Vector3(0, 1.3 * (other.n as Node3D).scale.y, 0)
		var dv := Vector2((m.n as Node3D).global_position.x - pp.x, (m.n as Node3D).global_position.z - pp.z).length()
		var on_vesk: bool = r.gv and (r.gw as Vector3).distance_to(pp + Vector3(0, 1.2, 0)) < 1.5
		if on_vesk and dv <= GLANCE_R: continue                      # walked up: he is looked at (life107 / closeup392)
		if on_vesk:
			if float(m.gl) > 0.0:                                     # a glance under way
				m.gl = float(m.gl) - dt
				if float(m.gl) > 0.0: continue
				m.cd = randf_range(4.0, 9.0)
			elif float(m.cd) <= 0.0:                                  # a fresh glance
				m.gl = randf_range(0.7, 1.3); stats.glances += 1; continue
		else:
			m.gl = 0.0
			if r.gv: continue                                         # a fight (bots): leave it
			if spk and r.gn and m.get("about", false): continue       # the speaker's own look about, now and then
		# on the partner
		r.gv = true; r.gn = true; r.gw = ohead
		if float(r.gt) <= 0.05: r.gt = randf_range(1.0, 2.5)
		stats.redirect += 1
	# ---- out of step: the same clip within 0.08 s
	g.lock_t -= dt
	if g.lock_t <= 0.0:
		g.lock_t = 2.0
		for i in mem.size():
			for j in range(i + 1, mem.size()):
				var a: AnimationPlayer = mem[i].r.ap; var b: AnimationPlayer = mem[j].r.ap
				if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b): continue
				if a.current_animation == "" or a.current_animation != b.current_animation: continue
				var ln := b.current_animation_length
				if ln > 0.5 and absf(a.current_animation_position - b.current_animation_position) < 0.08:
					b.seek(fmod(b.current_animation_position + ln * 0.5, ln), false)
					stats.desync += 1

## life43's pairs had no murmur: snd114's, at the nearest calm pair's middle, on its timing
func _murmur(mid: Vector3, pp: Vector3, dt: float) -> void:
	mur_t -= dt
	if mur_t > 0.0: return
	mur_t = randf_range(6.0, 11.0)
	if mid == Vector3.INF or not Snd.has_sound("s114_murmur"): return
	if pp.distance_to(mid) > 12.0: return
	Snd.at("s114_murmur", mid + Vector3(0, 1.4, 0), -14.0, 0.07, 3.0)
	stats.murmurs += 1
