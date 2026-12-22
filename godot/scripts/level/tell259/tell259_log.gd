extends Node
## tell259 logger (`--tell259-log[=out]`): every hit Vesk takes, with the attack that landed it and what told it was coming.
## Run with a fight driver (enemy-test zone runs: `--enemy-test=zone --story-from=<zone> --et-bot [--et-stay] --no-cutscenes`).
## Every physics frame it keeps 3 s of history per enemy (bots group + the boss): its attack phase (kind-specific: Roller fuse,
## Hornet aim, Riveter / Chief wind-up, Chief charge, Crane Bot wind / drop / sweep / quake ...), whether it was in the camera's
## picture (in the frustum, within 45 m, nothing solid in front), and the sounds that started within 3 m of it (pool3).
## Enemy shots are tagged with the bot that fired them.
## On each hit (combat.hurt_player -> Game.player_hit_from) the attacker is the shot's owner, else the nearest bot within 2.5 m
## of where the hit came from, else the boss when it is in the fight, else "hazard". For that attack it records:
##   windup   how long its attack phase ran before the hit (ms); for shots: wind-up + flight
##   seen     share of the last 1.2 s before the hit the attacker (or its shot) was in the picture
##   cue      audible sounds from it in the 1.5 s before the hit (volume_db >= -12)
##   flash    its attack phase drives a glow (known per kind)
## and flags it UNTOLD when it was never in the picture and had no audible cue, or the windup was under 250 ms.
## Prints "[tell259]" rows, a per-attack summary, writes them to out on quit (or after --tell259-secs=N).

const HIST := 3.0
var out := ""
var secs := 0.0
var t := 0.0
var hist := {}        # instance id -> Array of [t, phase, seen]
var phase_since := {} # instance id -> [phase, t0]
var last_attack := {} # instance id -> [phase, t0, t_end] of the last finished attack phase
var snds: Array = []  # [t, key, pos, db]
var _seen_p := {}
var _wind := {}       # crew / Chief bot id -> its shoot_t last tick
var _fired := {}      # crew / Chief bot id -> t its rivet left (shoot_t ran out): who fired, when two crewmates stand together
var shot_src := {}    # shot node id -> { bot_id, kind, t, phase_ms }
var rows: Array = []
var hits: Array = []  # dicts
var cam: Camera3D
var _yl: Node = null
var drop_info := {}

func _ready() -> void:
	process_physics_priority = 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tell259-log="): out = a.substr(14)
		if a.begins_with("--tell259-secs="): secs = float(a.substr(15))
	Game.player_hit_from.connect(_on_hit)
	if OS.get_cmdline_user_args().has("--tell259-bumps"): _bumps.call_deferred()

## --tell259-bumps (with --enemy-test=crew --et-god, no --et-bot): Vesk walks into a crewmate again and again (from 3.5 m, 1.6 s
## each, 24 tries): how many touches turn into a hit, and how long after the touch
var bump_tries := 0
func _bumps() -> void:
	await get_tree().create_timer(6.0).timeout
	for i in 24:
		var crew := get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead") and kind_of(b) in ["crew", "chief"])
		if crew.is_empty(): break
		var m: Node3D = crew[i % crew.size()]
		var p: CharacterBody3D = Game.player
		var a := randf() * TAU
		var st := m.global_position + Vector3(sin(a), 0, cos(a)) * 3.5
		p.global_position = st + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO
		await get_tree().create_timer(0.2).timeout
		bump_tries += 1
		var t0 := t
		Input.action_press("move_forward")
		while t - t0 < 1.6 and is_instance_valid(m):
			var d := m.global_position - p.global_position
			Game.cam.yaw = atan2(d.x, d.z)
			await get_tree().physics_frame
		Input.action_release("move_forward")
		await get_tree().create_timer(1.4).timeout
	rows.append("bump tries %d" % bump_tries)
	_done()

static func kind_of(b: Node) -> String:
	var s: Script = b.get_script()
	var f := (s.resource_path.get_file().get_basename() if s else "?").replace("enemy_", "")
	if f == "roller" and b.get("plated"): return "plated"
	if f == "crew_roller": return "crew"
	return f

## the attack phase a bot is in right now ("" = none)
static func phase_of(b: Node) -> String:
	var k := kind_of(b)
	match k:
		"roller", "plated":
			return "fuse" if b.get("state") == "fuse" else ""
		"hornet":
			return "aim" if b.get("aiming") else ""
		"crew", "chief":
			if float(b.get("shoot_t") if b.get("shoot_t") != null else -1.0) >= 0.0: return "rivet_wind"
			var T := preload("res://scripts/level/tell259/tell259.gd")
			if T.inst and (T.inst.close as Dictionary).has(b.get_instance_id()): return "bump_wind"
			if k == "chief":
				var br := String(b.get("brain"))
				if br in ["fan_wind", "fan", "rev", "charge"]: return br
			return ""
		"cranebot":
			var st := String(b.get("state"))
			return st if st in ["slam", "drop", "hold", "spray", "crew", "sweep_wind", "sweep", "sweep_end", "quake_wind", "quake", "intro", "rip", "jib_stuck"] else ""
	return ""

func _enemies() -> Array:
	var l: Array = get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss")
	return l.filter(func(b): return is_instance_valid(b) and b is Node3D and not b.get("dead"))

func _center(b: Node3D) -> Vector3:
	return b.call("center") if b.has_method("center") else b.global_position + Vector3(0, 1.0, 0)

## the bot that fired a shot now at `p`: of the ones whose rivet left within the last 2 ticks the nearest, else the nearest.
## (By distance alone 9 of 257 crew rivets went to an idle crewmate beside the shooter and read as untold.)
func _shooter(p: Vector3, dt: float) -> Node3D:
	var best: Node3D = null; var bd := 3.0; var sure := false
	for b in _enemies():
		var d := _center(b).distance_to(p)
		if d >= 3.0: continue
		var f: bool = t - float(_fired.get(b.get_instance_id(), -9.0)) < dt * 2.5
		if (f and not sure) or (f == sure and d < bd): bd = d; best = b; sure = f
	return best

func _in_picture(p: Vector3) -> bool:
	if cam == null or not cam.is_position_in_frustum(p): return false
	var cp := cam.global_position
	if cp.distance_to(p) > 45.0: return false
	var q := PhysicsRayQueryParameters3D.create(cp, p); q.collision_mask = 1
	if Game.player: q.exclude = [Game.player.get_rid()]
	var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(p) < 1.2

func _physics_process(dt: float) -> void:
	t += dt
	if secs > 0.0 and t > secs: _done(); return
	cam = get_viewport().get_camera_3d()
	if Game.player == null: return
	for b in _enemies():
		var id: int = b.get_instance_id()
		var ph := phase_of(b)
		if b.get("shoot_t") != null:
			if float(_wind.get(id, -1.0)) >= 0.0 and float(b.shoot_t) < 0.0: _fired[id] = t
			_wind[id] = float(b.shoot_t)
		var seen := _in_picture(_center(b))
		var h: Array = hist.get(id, [])
		h.append([t, ph, seen])
		while not h.is_empty() and t - float(h[0][0]) > HIST: h.pop_front()
		hist[id] = h
		var ps: Array = phase_since.get(id, ["", t])
		if ps[0] != ph:
			if String(ps[0]) != "": last_attack[id] = [ps[0], float(ps[1]), t]
			phase_since[id] = [ph, t]
	# sounds that just started (3D pool)
	for pl in (Snd.get("pool3") as Array):
		if not is_instance_valid(pl): continue
		var on: bool = pl.playing and pl.get_playback_position() < 0.1
		var pid: int = pl.get_instance_id()
		if on and not _seen_p.get(pid, false):
			var sp: Vector3 = (pl as Node3D).global_position
			var who := 0; var wd := 3.0
			for b in _enemies():
				var d: float = _center(b).distance_to(sp)
				if d < wd: wd = d; who = b.get_instance_id()
			snds.append([t, String(pl.get_meta("n", "?")), sp, pl.volume_db, who])
		_seen_p[pid] = on
	while not snds.is_empty() and t - float(snds[0][0]) > HIST: snds.pop_front()
	# the yard trolley's crate drops (yard_life.gd): when each appeared, whether it (or its floor ring) was in the picture
	if _yl == null: _yl = Game.level.find_child("YardLife", true, false) if Game.level else null
	if _yl:
		for d in _yl.get("drops"):
			var dn = d.get("node")
			if not is_instance_valid(dn): continue
			var did: int = dn.get_instance_id()
			if not drop_info.has(did): drop_info[did] = { t = t, seen = [], tgt = (_yl as Node3D).to_global(d.target), node = dn }
			if not d.landed:
				(drop_info[did].seen as Array).append([t, _in_picture((dn as Node3D).global_position) or _in_picture(drop_info[did].tgt)])
				for sd in snds:
					if float(sd[0]) >= float(drop_info[did].t) - 0.05 and (sd[2] as Vector3).distance_to((dn as Node3D).global_position) < 4.0: drop_info[did].heard = true
	# shots: tag new ones with the bot that fired them
	var c: Node = Game.combat
	if c:
		for s in c.get("shots"):
			var n = s.get("node")
			if not is_instance_valid(n): continue
			var nid: int = n.get_instance_id()
			if shot_src.has(nid): continue
			var best := _shooter((n as Node3D).global_position, dt)
			var info := { t = t, bot = best.get_instance_id() if best else 0, kind = kind_of(best) if best else "?", wind = 0.0, node = n, p0 = (n as Node3D).global_position, seen = [] }
			if best:
				var a := _attack_of(best)
				info.wind = float(a[1]); info.phase = a[0]; info.t0 = float(a[2])
			shot_src[nid] = info
		for nid in shot_src.keys():
			var info: Dictionary = shot_src[nid]
			if is_instance_valid(info.node): (info.seen as Array).append([t, _in_picture((info.node as Node3D).global_position)])
			elif t - float(info.t) > 4.0: shot_src.erase(nid)

## the bot's attack now or just ended (0.4 s): [phase, its length so far / in all, start time]
func _attack_of(b: Node) -> Array:
	# the run of attack phases (any, back to back: fan_wind > fan, aim > shot ...) going on now or ended under 0.4 s ago
	var h: Array = hist.get(b.get_instance_id(), [])
	var k := h.size() - 1
	while k >= 0 and String(h[k][1]) == "" and t - float(h[k][0]) < 0.4: k -= 1
	if k < 0 or String(h[k][1]) == "": return ["", 0.0, t]
	var end_t := float(h[k][0])
	var names := []
	while k >= 0 and String(h[k][1]) != "":
		if names.is_empty() or names[0] != h[k][1]: names.push_front(h[k][1])
		k -= 1
	var t0 := float(h[k + 1][0])
	return [">".join(names), end_t - t0 + (t - end_t if end_t >= t - 0.02 else 0.0), t0]

func _on_hit(from: Vector3) -> void:
	var p: Vector3 = Game.player.global_position
	var rec := { t = t, kind = "hazard", attack = "", windup = 0.0, seen = 0.0, cue = [], src = "" }
	# a shot that just hit: the nearest tagged shot to where it came from
	var shot: Dictionary = {}
	var sd := 2.0
	for nid in shot_src:
		var info: Dictionary = shot_src[nid]
		if not is_instance_valid(info.node): continue
		var np := (info.node as Node3D).global_position
		var d := np.distance_to(from)
		# f666: since hurt495 `from` is where the shot was fired, not where it hit: then it is the shot at Vesk that started there
		if (info.p0 as Vector3).distance_to(from) < 1.5: d = minf(d, np.distance_to(p + Vector3(0, 0.9, 0)))
		if d < sd: sd = d; shot = info
	var bot: Node3D = null
	var drop: Dictionary = {}
	for did in drop_info:
		var di: Dictionary = drop_info[did]
		if t - float(di.t) < 5.0 and (di.tgt as Vector3).distance_to(from) < 0.5: drop = di
	if not drop.is_empty():
		rec.kind = "yard_crate"; rec.attack = "drop"; rec.windup = t - float(drop.t); rec.src = "hazard"
		var sn := 0; var sy := 0
		for e in drop.seen: sn += 1; sy += int(e[1])
		rec.seen = float(sy) / maxf(sn, 1)
		for s in snds:
			if float(s[0]) >= float(drop.t) - 0.1 and is_instance_valid(drop.node) and (s[2] as Vector3).distance_to((drop.node as Node3D).global_position) < 4.0 \
					and not String(s[1]).begins_with("yard_crate_land"): rec.cue.append(String(s[1]))
	elif not shot.is_empty():
		rec.kind = shot.kind; rec.attack = "shot (" + String(shot.get("phase", "")) + ")"
		rec.windup = float(shot.wind) + (t - float(shot.t))
		rec.t0 = float(shot.get("t0", shot.t))
		rec.src = "shot"
		bot = instance_from_id(int(shot.bot)) as Node3D if int(shot.bot) != 0 and is_instance_valid(instance_from_id(int(shot.bot))) else null
		var sn := 0; var sy := 0
		for e in shot.seen: if t - float(e[0]) <= 1.2: sn += 1; sy += int(e[1])
		rec.shot_seen = float(sy) / maxf(sn, 1)
	else:
		var bd := 2.5
		for b in _enemies():
			if b.is_in_group("boss"): continue
			var d: float = (b as Node3D).global_position.distance_to(from)
			if d < bd: bd = d; bot = b
		if bot == null:
			for b in get_tree().get_nodes_in_group("boss"):
				if is_instance_valid(b) and (b as Node3D).global_position.distance_to(p) < 30.0: bot = b
		if bot:
			rec.kind = kind_of(bot)
			var a := _attack_of(bot)
			rec.attack = a[0] if a[0] != "" else ("contact" if not bot.is_in_group("boss") else String(bot.get("state")))
			rec.windup = (t - float(a[2])) if a[0] != "" else 0.0
			rec.t0 = float(a[2])
			# the boss: the wind-up is the whole chain of attack phases before the hit
			if bot.is_in_group("boss"):
				var h: Array = hist.get(bot.get_instance_id(), [])
				var k := h.size() - 1
				# f666: the rivet fan's shots fly up to 1.5 s after the cab has gone back to idle; without this they read as 0 ms
				while k >= 0 and String(h[k][1]) == "" and t - float(h[k][0]) < 1.6: k -= 1
				if k < 0 or String(h[k][1]) == "": k = h.size() - 1
				while k >= 0 and String(h[k][1]) != "": k -= 1
				rec.windup = t - float(h[k + 1][0]) if k + 1 < h.size() else 0.0
				rec.t0 = t - float(rec.windup)
				var chain := []
				for e in h: if String(e[1]) != "" and (chain.is_empty() or chain[-1] != e[1]): chain.append(e[1])
				rec.attack = ">".join(chain.slice(-3)) if not chain.is_empty() else rec.attack
	if bot:
		var h: Array = hist.get(bot.get_instance_id(), [])
		var n := 0; var y := 0
		var w0 := maxf(float(rec.get("t0", t - 1.2)) - 0.1, t - 1.5)
		for e in h: if float(e[0]) >= w0: n += 1; y += int(e[2])
		rec.seen = float(y) / maxf(n, 1)
		var bc := _center(bot)
		for s in snds:
			if float(s[0]) < maxf(float(rec.get("t0", t - 1.5)) - 0.3, t - 2.5) or t - float(s[0]) < 0.05: continue
			if (int(s[4]) == bot.get_instance_id() or (s[2] as Vector3).distance_to(bc) < 2.0) and float(s[3]) >= -12.0 and not String(s[1]).begins_with("roller_roll"): rec.cue.append(String(s[1]))
	var seen_any: bool = float(rec.seen) > 0.0 or float(rec.get("shot_seen", 0.0)) > 0.0
	rec.untold = rec.kind != "hazard" and ((not seen_any and (rec.cue as Array).is_empty()) or float(rec.windup) < 0.25)
	hits.append(rec)
	var line := "t %6.1f  %-8s %-26s windup %4d ms  seen %3d%%%s  cue %s%s" % [t, rec.kind, String(rec.attack).left(26), int(float(rec.windup) * 1000.0),
		int(float(rec.seen) * 100.0), (" (shot %d%%)" % int(float(rec.shot_seen) * 100.0)) if rec.has("shot_seen") else "",
		",".join(Array(rec.cue).slice(0, 4)) if not (rec.cue as Array).is_empty() else "-", "   UNTOLD" if rec.untold else ""] + _by()
	rows.append(line); print("[tell259] ", line)

## f666: the script line that dealt the hit (a hit with no attack phase of its own is otherwise credited to whoever stands nearest)
func _by() -> String:
	for f in get_stack():
		var s := String(f.source).get_file()
		if s not in ["tell259_log.gd", "combat.gd", "game.gd"]: return "   by %s:%d" % [s, f.line]
	return "   by combat.gd (a shot)"

func _exit_tree() -> void:
	_done(false)

var _did := false
func _done(quit := true) -> void:
	if _did: return
	_did = true
	var by := {}
	for h in hits:
		var k := "%s %s" % [h.kind, String(h.attack).split(">")[-1] if h.kind == "cranebot" else (String(h.attack).split(" ")[0])]
		var e: Array = by.get(k, [0, 0, 0.0])
		e[0] += 1; e[1] += int(h.untold); e[2] += float(h.windup)
		by[k] = e
	rows.append("summary: %d hits, %d untold" % [hits.size(), hits.filter(func(h): return h.untold).size()])
	if not drop_info.is_empty():
		var heard := 0; var seen := 0
		for did in drop_info:
			var di: Dictionary = drop_info[did]
			if di.get("heard", false): heard += 1
			if (di.seen as Array).any(func(e): return e[1]): seen += 1
		rows.append("  yard crate drops %d: heard before landing %d, ring/crate in the picture %d" % [drop_info.size(), heard, seen])
	for k in by: rows.append("  %-28s hits %3d  untold %3d  mean windup %4d ms" % [k, by[k][0], by[k][1], int(by[k][2] / maxf(by[k][0], 1) * 1000.0)])
	for r in rows.slice(rows.size() - by.size() - 1): print("[tell259] ", r)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	if quit: get_tree().quit()
