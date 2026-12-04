extends Node
## Enemy readability probe (`--foes-probe`, with an --enemy-test run; foes21 pass). Watches every regular bot
## each physics tick and prints a per-type summary when the test quits (and every 30 s):
##   wind     attack wind-ups seen (roller fuse, hornet aim, crew rivet cock, welder torch, hoarder whirl,
##            chief fan / rev / orders): count, mean length, share that started on screen, the bot's height on a
##            390 px tall phone screen at the start, and how many started within 0.15 s of another of its type
##   turn     the visible facing (head/cap, else the model): peak and 98th-percentile yaw rate (deg/s) and
##            the share of ticks over 540 deg/s (a snap); "away" = share of ticks a ground bot that is
##            closing on Vesk shows him its back (more than 100 degrees off)
##   still    share of live, unpaused ticks where the whole model didn't move at all (a frozen idle)
##   hits     hits Vesk landed: count, light / heavy (>= 1.8), mean hit-stop added on that tick (ms) for
##            non-lethal light / heavy hits, peak model displacement in the next 0.3 s (cm), knockback speed
## Stills: `--fp-snap=<kind>:<wind label|hit>:<delay s>:<out.png>` (windowed, gl_compatibility, try
## `--resolution 844x390`) saves the game camera's view that long after the first such wind-up (or hit) and quits.
## Costs nothing unless the flag is given.

var on := OS.get_cmdline_user_args().has("--foes-probe")
var st := {}          # kind -> stats
var bots := {}        # instance id -> per-bot tracking
var hits: Array = []  # pending hit samples { bot, kind, amt, t0, peak, kb, stop, kill }
var tick := 0
var last_stop := 0.0
var report_t := 30.0
var snap: Array = []  # kind, label, delay, path
var snap_t := -1.0
var snap_path := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fp-snap="): snap = Array(a.substr(10).split(":")); on = true
	if not on: set_physics_process(false); return
	Game.bot_hit.connect(_on_hit)

func _kind(b: Node) -> String:
	var k: String = b.kind() if b.has_method("kind") else "?"
	if b.get("plated") == true: k = "plated"
	return k

func _s(k: String) -> Dictionary:
	if not st.has(k):
		st[k] = { winds = 0, wind_len = 0.0, wind_on = 0, wind_px = 0.0, wind_sync = 0, last_starts = [],
			ticks = 0, still = 0, snaps = 0, rates = [], away = 0, away_n = 0,
			hits = 0, light = 0, heavy = 0, stop_l = 0.0, nl_l = 0, stop_h = 0.0, nl_h = 0, disp = 0.0, kb = 0.0, kills = 0 }
	return st[k]

## Is the bot winding up an attack right now? (label or "")
func _winding(b: Node) -> String:
	var k := _kind(b)
	match k:
		"roller", "plated": return "fuse" if b.get("state") == "fuse" else ""
		"hornet": return "aim" if b.get("aiming") else ""
		"crew_roller": return "rivet" if float(b.get("shoot_t")) >= 0.0 else ""
		"welder": return "torch" if b.get("state") == "aim" else ""
		"hoarder": return "toss" if b.get("state") == "wind" else ""
		"chief":
			var br: String = b.get("brain")
			if br in ["fan_wind", "rev", "order"]: return br
			if br == "fan" and float(b.get("shoot_t")) >= 0.0: return "fan_wind"
			return ""
		"patch": return "link" if b.get("state") == "link" else ""
	return ""

func _face_node(b: Node) -> Node3D:
	var cap = b.get("cap")
	if cap is Node3D and is_instance_valid(cap): return cap
	var m = b.get("model")
	return m if m is Node3D else b

func _on_hit(b: Node, amt: float) -> void:
	if not (b is Node3D) or b.is_in_group("boss"): return
	if snap.size() == 4 and snap_t < 0.0 and snap[1] == "hit" and _kind(b) == snap[0]: snap_t = float(snap[2])
	var m = b.get("model")
	hits.append({ bot = b, kind = _kind(b), amt = amt, t0 = tick, peak = 0.0, kb = 0.0,
		m0 = (m as Node3D).position if m is Node3D else Vector3.ZERO, stop0 = FX.stop_total, stop = -1.0, kill = false })

func _physics_process(_dt: float) -> void:
	tick += 1
	var cam := get_viewport().get_camera_3d()
	var vp := get_viewport().get_visible_rect().size
	var now := float(tick) / Engine.physics_ticks_per_second
	var paused := Game.input_locked or Game.player == null
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or b.is_in_group("boss") and _kind(b) != "chief": continue
		var id: int = b.get_instance_id()
		var k := _kind(b)
		var s := _s(k)
		var fnode := _face_node(b)
		var m = b.get("model")
		if not bots.has(id): bots[id] = { wind = "", w0 = 0.0, yaw = INF, xf = Transform3D(), kind = k }
		var tr: Dictionary = bots[id]
		if paused: continue
		s.ticks += 1
		# frozen: the visible model's whole transform is identical to last tick
		var xf: Transform3D = (m as Node3D).global_transform if m is Node3D else (b as Node3D).global_transform
		xf = xf * fnode.global_transform     # (the head too: a still body with a bobbing head isn't frozen)
		if xf.is_equal_approx(tr.xf): s.still += 1
		tr.xf = xf
		# facing yaw rate
		var fwd: Vector3 = fnode.global_basis.z; fwd.y = 0
		if fwd.length() > 0.1:
			var yaw := atan2(fwd.x, fwd.z)
			if tr.yaw != INF:
				var rate := absf(rad_to_deg(angle_difference(tr.yaw, yaw))) * Engine.physics_ticks_per_second
				(s.rates as Array).append(rate)
				if rate > 540.0: s.snaps += 1
			tr.yaw = yaw
			# ground bots closing on Vesk: do they show him their face?
			if not b.get("flier") and Game.player:
				var to: Vector3 = Game.player.global_position - (b as Node3D).global_position; to.y = 0
				var v: Vector3 = b.velocity; v.y = 0
				if to.length() > 1.5 and v.length() > 0.5 and v.normalized().dot(to.normalized()) > 0.3:
					s.away_n += 1
					if rad_to_deg(absf(fwd.normalized().angle_to(to.normalized()))) > 100.0: s.away += 1
		# wind-ups
		var w := _winding(b)
		if w != "" and tr.wind != w:
			tr.wind = w; tr.w0 = now
			if snap.size() == 4 and snap_t < 0.0 and snap[0] == k and snap[1] == w: snap_t = float(snap[2])
			s.winds += 1
			for t0 in s.last_starts: if absf(now - float(t0)) < 0.15: s.wind_sync += 1; break
			(s.last_starts as Array).append(now)
			if k in ["roller", "plated"]: print("[foes-probe] %s fuse t=%.2f d=%.1f" % [k, now, (b as Node3D).global_position.distance_to(Game.player.global_position)])
			if (s.last_starts as Array).size() > 6: (s.last_starts as Array).pop_front()
			if cam:
				var c: Vector3 = b.center()
				var on_scr := not cam.is_position_behind(c) and Rect2(Vector2.ZERO, vp).has_point(cam.unproject_position(c))
				if on_scr:
					s.wind_on += 1
					var h := (cam.unproject_position(c - Vector3(0, 0.45, 0)) - cam.unproject_position(c + Vector3(0, 0.45, 0))).length()
					s.wind_px += h / vp.y * 390.0
		elif w == "" and tr.wind != "":
			s.wind_len += now - tr.w0
			tr.wind = ""
	# hit samples: hit-stop added on the hit tick, model displacement / knockback over 0.3 s
	for i in range(hits.size() - 1, -1, -1):
		var h: Dictionary = hits[i]
		var b = h.bot
		if h.stop < 0.0: h.stop = FX.stop_total - h.stop0
		var alive: bool = is_instance_valid(b) and not b.get("dead")
		if tick - int(h.t0) <= 1 and not alive: h.kill = true
		if alive:
			var m = b.get("model")
			if m is Node3D: h.peak = maxf(h.peak, ((m as Node3D).position - (h.m0 as Vector3)).length() + absf((m as Node3D).rotation.x) * 0.3 + absf((m as Node3D).rotation.z) * 0.3)
			var v: Vector3 = b.velocity if b is CharacterBody3D else Vector3.ZERO; v.y = 0
			h.kb = maxf(h.kb, v.length())
		if tick - int(h.t0) > 18 or not is_instance_valid(b):
			var s := _s(h.kind)
			s.hits += 1
			if h.kill: s.kills += 1
			if h.amt >= 1.8: s.heavy += 1
			else: s.light += 1
			if not h.kill:
				if h.amt >= 1.8: s.stop_h += h.stop; s.nl_h += 1
				else: s.stop_l += h.stop; s.nl_l += 1
				s.disp += h.peak; s.kb += h.kb
			hits.remove_at(i)
	if snap_t >= 0.0:
		snap_t -= _dt
		if snap_t < 0.0: snap_path = snap[3]; _save.call_deferred(); snap = []
	report_t -= _dt
	if report_t <= 0.0: report_t = 30.0; report()

func _exit_tree() -> void:
	if on: report()

func report() -> void:
	for k in st:
		var s: Dictionary = st[k]
		var rates: Array = s.rates.duplicate(); rates.sort()
		var p98: float = rates[int(rates.size() * 0.98)] if rates.size() > 10 else 0.0
		var pk: float = rates[-1] if rates.size() > 0 else 0.0
		var nl: int = maxi(1, s.hits - s.kills)
		print("[foes-probe] %-11s wind %d len %.2fs onscr %d%% px %.0f sync %d | turn pk %.0f p98 %.0f snap %.1f%% away %.0f%% | still %.1f%% | hits %d (L%d H%d) kills %d stop L %.0fms H %.0fms disp %.0fcm kb %.1f" % [
			k, s.winds, s.wind_len / maxf(1, s.winds), 100.0 * s.wind_on / maxf(1, s.winds), s.wind_px / maxf(1, s.wind_on), s.wind_sync,
			pk, p98, 100.0 * s.snaps / maxf(1, s.ticks), 100.0 * s.away / maxf(1, s.away_n),
			100.0 * s.still / maxf(1, s.ticks),
			s.hits, s.light, s.heavy, s.kills, 1000.0 * s.stop_l / maxf(1, s.nl_l), 1000.0 * s.stop_h / maxf(1, s.nl_h), 100.0 * s.disp / nl, s.kb / nl])

func _save() -> void:
	await RenderingServer.frame_post_draw
	var path := snap_path
	get_viewport().get_texture().get_image().save_png(path)
	print("[foes-probe] saved ", path)
	get_tree().quit()
