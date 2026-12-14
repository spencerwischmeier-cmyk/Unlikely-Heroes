extends Node
## death407 logger (`--death407-log[=out.tsv]`): every enemy death in level 1 (Roller, Plated Roller, Hornet, Work Crew
## member, Crew Chief and its squad, the Crane Bot's defeat) and how it reads. A bot is registered while it is in the
## "bots" group; its `died` signal (die() and a wrench launch) starts a record with the drawn model's world pose just
## before the death. Then every physics tick (priority 1000, after every bot) until 0.2 s after it is freed (5 s at most):
##   react    game ms (hit-stop excluded) from the death to the first visible change (model turns > 3 deg, moves 3 cm or squashes 4%, or freed)
##   read     ms until the death is past anything a hit flinch does (turn > 40 deg, move 0.6 m, squash 18%, burst):
##            until then a death can pass for a stagger (flinch403 caps a hit lean at 0.6 rad / 34 deg)
##   burst    ms until the body is gone (the burst)
##   threat   ms each threat sign stays up after the death: warn (roller fuse ring), aim (hornet aim line), glint (crew
##            rivet glint), lane (Chief charge lane), eyes (lit eyes), fuse (fuse-red glow)
##   cols     collision bodies under the bot still on a layer after the death (would block shots, paths or the camera)
##   hurt     ms after the death that Vesk was hurt from within 3 m of the dead bot (contact/blast after the kill)
##   snd      death sounds started within 3 m of the bot from the death to 0.2 s after the burst (key@ms/pitch)
##   group    deaths within 0.1 s of each other (a multi-kill) and the death sounds the whole group got
##   hud      ticks until the fight HUD's "N LEFT" count drops (-1: it did not, in 1 s), tally (counted in the zone card)
## Writes DEATH rows (+ GROUP rows) on quit and every 20 s.
const WIN := 5.0
const DEATH_SND := ["chars_bot_break", "explode_small", "chars_hornet_dive", "os_hiss", "roller_roll", "melee_hit",
	"boss_defeat", "crane_warn", "boss_hiccup", "chars_crane_hurt"]
var out := "user://death407.tsv"
var rows: PackedStringArray = []
var reg := {}               # bot id -> true
var live: Array = []
var done: Array = []
var sounds: Array = []      # [t, key, pos (Vector3 or null), pitch]
var dsounds: Array = []     # death-family sounds only (kept for the GROUP rows)
var prev_play := {}         # player id -> [stream rid, pos]
var last_hit := {}          # bot id -> [tick, src, amount]
var left_now := -1
var t := 0.0
var _flush := 0.0
var _done := false
var boss_rec = null

func _ready() -> void:
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--death407-log="): out = a.substr(15)
	Game.bot_hit.connect(_on_hit)
	Game.player_hit_from.connect(_on_hurt)
	Game.boss_health.connect(_on_boss)
	rows.append("row\tkind\tt\tsd\tmode\tsrc\tamount\ttier\ton\tdist\treact_ms\tread_ms\tburst_ms\tthreat\tcols\thurt_ms\tsnd\tgroup\thud_ticks\ttally")
	get_tree().root.tree_exiting.connect(_write)

func _on_hit(b: Node, amount: float) -> void:
	var src := String(Game.combat.get("src")) if Game.combat and Game.combat.get("src") != null else ""
	last_hit[b.get_instance_id()] = [Engine.get_physics_frames(), src, amount]

func _tier(src: String, amount: float) -> int:
	if src in ["finisher", "slam", "bomb", "airburst", "lance"]: return 2
	if src in ["wrench", "punch", "stomp", "parry"] or amount >= 1.8: return 1
	return 0

func _kind(b: Node) -> String:
	var k: String = b.kind() if b.has_method("kind") else "?"
	if b.get("plated") == true: k = "plated"
	if b.get("squad") != null and b.get("kit") != null or b.get("lane") != null: k = "chief"
	return k

func _model(b: Node) -> Node3D:
	var m = b.get("model")
	return m as Node3D if m is Node3D and is_instance_valid(m) else (b as Node3D)

func _view(p: Vector3) -> Array:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return [false, 0.0]
	var on := not cam.is_position_behind(p)
	if on:
		var s := cam.unproject_position(p) / get_viewport().get_visible_rect().size
		on = s.x > 0.0 and s.x < 1.0 and s.y > 0.0 and s.y < 1.0
	return [on, cam.global_position.distance_to(p)]

func _register(b: Node) -> void:
	var id := b.get_instance_id()
	if reg.has(id): return
	reg[id] = true
	b.died.connect(_on_died.bind(b))

func _on_died(_x, b: Node) -> void:
	if _done or not is_instance_valid(b): return
	var id := b.get_instance_id()
	var lh: Array = last_hit.get(id, [-99, "", 0.0])
	var f := Engine.get_physics_frames()
	var by_hit: bool = f - int(lh[0]) <= 1
	var m := _model(b)
	var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position
	var v := _view(c)
	var r := { bot = b, id = id, kind = _kind(b), t0 = t, f0 = f, pose = m.global_transform, model = m, pos = c,
		sd = b.has_meta(&"self_destruct") or not by_hit, src = (lh[1] if by_hit else "-"), amount = (lh[2] if by_hit else 0.0),
		on = v[0], dist = v[1], react = -1.0, read = -1.0, burst = -1.0, threat = {}, cols = "", hurt = -1.0,
		left0 = left_now, hud = -1, freed = false, gone_t = -1.0, mode = "", tally = "" }
	r.cols_due = f + 1
	r.k0 = _kills()
	b.tree_exiting.connect(func(): r.freed = true; if r.burst < 0.0: r.burst = (t - r.t0) * 1000.0)
	live.append(r)

func _on_hurt(from: Vector3) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and not b.get("dead") and ((b as Node3D).global_position.distance_to(from) < 1.2 or (b.has_method("center") and (b.center() as Vector3).distance_to(from) < 1.2)): return
	for r in live + done.slice(maxi(0, done.size() - 20)):
		if r.hurt >= 0.0 or t - r.t0 > 1.5: continue
		var p: Vector3 = r.pos
		if is_instance_valid(r.bot) and r.bot is Node3D: p = (r.bot as Node3D).global_position
		if from.distance_to(p) < 3.0 or from.distance_to(r.pos) < 3.0: r.hurt = (t - r.t0) * 1000.0

func _on_boss(_n: String, frac: float) -> void:
	if frac > 0.0 or boss_rec != null: return
	var bs := get_tree().get_nodes_in_group("boss")
	if bs.is_empty(): return
	var b: Node3D = bs[0]
	var cab = b.get("cab_model")
	var m: Node3D = cab if cab is Node3D else b
	var lh: Array = last_hit.get(b.get_instance_id(), [-99, "", 0.0])
	var v := _view(b.global_position)
	boss_rec = { bot = b, id = b.get_instance_id(), kind = "crane", t0 = t, f0 = Engine.get_physics_frames(), pose = m.global_transform, model = m,
		pos = b.global_position, sd = false, src = lh[1], amount = lh[2], on = v[0], dist = v[1], react = -1.0, read = -1.0, burst = -1.0,
		threat = {}, cols = "", hurt = -1.0, left0 = -1, hud = -1, freed = false, gone_t = -1.0, mode = "dying", tally = "-", k0 = -1, cols_due = Engine.get_physics_frames() + 1 }
	live.append(boss_rec)

static func _ang(a: Basis, b: Basis) -> float:
	var q := Quaternion(a.orthonormalized()).inverse() * Quaternion(b.orthonormalized())
	return rad_to_deg(2.0 * acos(clampf(absf(q.w), 0.0, 1.0)))

static func _scl(a: Basis, b: Basis) -> float:
	var sa := a.get_scale(); var sb := b.get_scale()
	return maxf(absf(sb.x / maxf(sa.x, 1e-4) - 1.0), maxf(absf(sb.y / maxf(sa.y, 1e-4) - 1.0), absf(sb.z / maxf(sa.z, 1e-4) - 1.0)))

func _poll_sounds() -> void:
	for arr in [Snd.pool3, Snd.pool]:
		for p in arr:
			var id: int = p.get_instance_id()
			if not p.playing:
				prev_play.erase(id); continue
			var pos: float = p.get_playback_position()
			var sid: int = p.stream.get_instance_id() if p.stream else 0
			var pv: Array = prev_play.get(id, [0, -1.0])
			if pv[0] != sid or pos + 0.02 < float(pv[1]) or float(pv[1]) < 0.0:
				var ev := [t, String(p.get_meta("n", "")), (p as Node3D).global_position if p is Node3D else null, p.pitch_scale]
				sounds.append(ev)
				if String(ev[1]).begins_with("hr_") or String(ev[1]) in DEATH_SND: dsounds.append(ev)
			prev_play[id] = [sid, pos]
	while sounds.size() > 0 and t - float(sounds[0][0]) > 8.0: sounds.pop_front()

func _kills() -> int:
	var h = Game.hud
	if h == null or not is_instance_valid(h): return -1
	var zr = h.get("zone_run")
	if not (zr is Dictionary) or zr.is_empty(): return -1
	return int(zr.kills)

func _left() -> int:
	var st = Game.story
	if st == null or not st.get("active"): return -1
	var n := 0
	for b in st.get("alive"):
		if is_instance_valid(b) and not b.get("dead"): n += 1
	return n

func _physics_process(dt: float) -> void:
	if _done: return
	t += dt
	_poll_sounds()
	for b in get_tree().get_nodes_in_group("bots"): if b.has_signal("died"): _register(b)
	var ln := _left()
	var f := Engine.get_physics_frames()
	for r in live.duplicate():
		var b = r.bot
		var alive: bool = is_instance_valid(b) and not r.freed
		if alive and r.kind == "crane" and String(b.get("state")) == "off":
			alive = false
			if r.burst < 0.0: r.burst = (t - r.t0) * 1000.0
		var m = r.model
		if alive and f >= r.cols_due and r.cols == "":
			r.cols = _cols(b)
			if r.mode == "": r.mode = _mode(b)
			var k1 := _kills()
			r.tally = "-" if k1 < 0 or r.k0 < 0 else str(k1 - r.k0)
		if r.react < 0:
			if not alive or not is_instance_valid(m): r.react = (t - r.t0) * 1000.0
			else:
				var g: Transform3D = (m as Node3D).global_transform
				if _ang(r.pose.basis, g.basis) > 3.0 or r.pose.origin.distance_to(g.origin) > 0.03 or _scl(r.pose.basis, g.basis) > 0.04: r.react = (t - r.t0) * 1000.0
		if r.read < 0.0:
			if not alive or not is_instance_valid(m): r.read = (t - r.t0) * 1000.0
			else:
				var g: Transform3D = (m as Node3D).global_transform
				if _ang(r.pose.basis, g.basis) > 40.0 or r.pose.origin.distance_to(g.origin) > 0.6 or _scl(r.pose.basis, g.basis) > 0.18: r.read = (t - r.t0) * 1000.0
		if alive: _threats(r, b)
		if r.hud < 0 and r.left0 > 0 and ln >= 0 and ln < r.left0: r.hud = f - r.f0
		if not alive and r.gone_t < 0.0: r.gone_t = t
		if (r.gone_t >= 0.0 and t - r.gone_t > 0.25) or t - r.t0 > WIN:
			if r.hud < 0 and r.left0 > 0 and ln >= 0 and ln < r.left0: r.hud = f - r.f0
			_finish(r)
	left_now = ln
	_flush += dt
	if _flush > 20.0: _flush = 0.0; _write(false)

func _mode(b: Node) -> String:
	if b.get("state") == "launched": return "launch"
	if b.has_meta(&"d407_mode"): return String(b.get_meta(&"d407_mode"))
	var fk = b.get("fall_kind")
	if fk != null and String(fk) != "": return "h_" + String(fk)
	if b.get("death_mode") != null and String(b.get("death_mode")) != "": return String(b.death_mode)
	var hr := preload("res://scripts/chars/hit_react.gd")
	return String(hr._last.get(b.kind(), "?")) if b.has_method("kind") else "?"

func _cols(b: Node) -> String:
	var outs: PackedStringArray = []
	var st: Array = [b]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if n is CollisionObject3D and (n as CollisionObject3D).collision_layer != 0 and n.process_mode != Node.PROCESS_MODE_DISABLED:
			outs.append("%s:%d" % [n.name, (n as CollisionObject3D).collision_layer])
	return ",".join(outs) if outs.size() > 0 else "none"

func _sign(r: Dictionary, k: String, on: bool) -> void:
	if on: r.threat[k] = (t - r.t0) * 1000.0

func _threats(r: Dictionary, b: Node) -> void:
	var w = b.get("warn")
	_sign(r, "warn", w is Node3D and is_instance_valid(w) and (w as Node3D).is_visible_in_tree())
	var al = b.get("aim_line")
	_sign(r, "aim", al is Node3D and is_instance_valid(al) and (al as Node3D).is_visible_in_tree())
	var gl = b.get("glint")
	_sign(r, "glint", gl is Node3D and is_instance_valid(gl) and (gl as Node3D).is_visible_in_tree())
	var la = b.get("lane")
	_sign(r, "lane", la is Node3D and is_instance_valid(la) and (la as Node3D).is_visible_in_tree())
	var lit := false
	var eyes = b.get("eyes")
	if eyes is Array:
		for e in eyes:
			if is_instance_valid(e.node) and (e.node as Node3D).is_visible_in_tree() and (e.mat as StandardMaterial3D).emission_energy_multiplier > 1.2: lit = true
	var em = b.get("eye_mat")
	if em is StandardMaterial3D and em.emission_enabled and em.emission_energy_multiplier > 1.2: lit = true
	_sign(r, "eyes", lit)
	var red := false
	var fm = b.get("flash_mats")
	if fm is Array:
		for m in fm:
			var sm := m as StandardMaterial3D
			if sm and sm.emission_enabled and sm.emission.r > 0.8 and sm.emission.g < 0.35 and sm.emission_energy_multiplier > 1.0: red = true
	_sign(r, "fuse", red)

func _finish(r: Dictionary) -> void:
	live.erase(r)
	if r.burst < 0.0 and r.freed: r.burst = (r.gone_t - r.t0) * 1000.0
	var hi: float = r.t0 + (r.burst / 1000.0 if r.burst >= 0.0 else WIN) + 0.2
	var sn: PackedStringArray = []
	for s in sounds:
		if float(s[0]) < r.t0 - 0.001 or float(s[0]) > hi: continue
		var k: String = s[1]
		if not (k.begins_with("hr_") or k in DEATH_SND): continue
		if s[2] != null and (s[2] as Vector3).distance_to(r.pos) > (8.0 if r.kind == "crane" else 3.0) and not (is_instance_valid(r.bot) and (s[2] as Vector3).distance_to((r.bot as Node3D).global_position) < 3.0): continue
		sn.append("%s@%d/%.2f" % [k, int((float(s[0]) - r.t0) * 1000.0), float(s[3])])
	r.snd = ";".join(sn) if sn.size() > 0 else "none"
	done.append(r)

func _groups() -> PackedStringArray:
	var outs: PackedStringArray = []
	var sorted := done.duplicate(); sorted.sort_custom(func(a, b): return a.t0 < b.t0)
	var i := 0
	while i < sorted.size():
		var g := [sorted[i]]; var j := i + 1
		while j < sorted.size() and sorted[j].t0 - sorted[i].t0 < 0.1: g.append(sorted[j]); j += 1
		if g.size() >= 3:
			var t0: float = g[0].t0
			var keys := {}; var pitches: Array = []; var n := 0
			var t1 := t0
			for r in g: t1 = maxf(t1, r.t0 + maxf(0.0, r.burst) / 1000.0)
			for s in dsounds:
				if float(s[0]) < t0 - 0.001 or float(s[0]) > t1 + 0.25: continue
				var k: String = s[1]
				if not (k.begins_with("hr_") or k in DEATH_SND): continue
				var near := false
				for r in g:
					if s[2] == null or (s[2] as Vector3).distance_to(r.pos) < 4.0: near = true
				if not near: continue
				n += 1; keys[k] = int(keys.get(k, 0)) + 1; pitches.append(float(s[3]))
			var ps := 0.0
			if pitches.size() > 1: ps = (pitches.max() as float) - (pitches.min() as float)
			outs.append("GROUP\t%d deaths\tt=%.2f\tspan_ms=%d\tsounds=%d\tpitch_spread=%.2f\t%s" % [g.size(), t0, int((t1 - t0) * 1000.0), n, ps, str(keys)])
		i = j
	return outs

func _write(final := true) -> void:
	if final:
		_done = true
		for r in live.duplicate(): _finish(r)     # (a test that quits mid-death, e.g. on the boss's defeat)
	var lines := rows.duplicate()
	for r in done:
		var th: PackedStringArray = []
		for k in r.threat: th.append("%s:%d" % [k, int(r.threat[k])])
		lines.append("DEATH\t%s\t%.2f\t%d\t%s\t%s\t%.1f\t%d\t%d\t%.1f\t%d\t%d\t%d\t%s\t%s\t%d\t%s\t\t%d\t%s" % [r.kind, r.t0, int(r.sd), r.mode, r.src, r.amount,
			_tier(r.src, r.amount), int(r.on), r.dist, int(r.react), int(r.read), int(r.burst), ",".join(th) if th.size() > 0 else "none", r.cols,
			int(r.hurt), r.snd, r.hud, r.tally])
	lines.append_array(_groups())
	var fh := FileAccess.open(out, FileAccess.WRITE)
	if fh: fh.store_string("\n".join(lines) + "\n"); fh.close()
	if final: print("[death407] wrote %d deaths to %s" % [done.size(), out])
