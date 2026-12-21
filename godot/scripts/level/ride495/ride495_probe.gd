extends Node
## ride495 probe. Three modes (all with --no-title --no-cutscenes --no-capture --save=<scratch>; add --no-bots for 1 and 2):
##  `--ride495-hit[=mover,...]`  Vesk stands still in the way of a ride on every floor spot its deck sweeps over or against
##     (a grid over the swept box plus 0.4 m): how far he is pushed, whether he is lifted, sunk, thrown (a one-tick jump
##     over 0.25 m), dropped off the level, or left inside the deck. Rides keep their normal motion.
##  `--ride495-wait`  the cargo lift: Vesk waits at each dock with the lift at 8 phases of its cycle: seconds until its
##     deck is level with the dock and slow enough to step on (< 1.5 m/s), and how long it then stays (< 0.5 m/s).
##  `--ride495-shot=<prefix>`  two stills of a ride's hover pods (needs a display: xvfb)
##  `--ride495-log`   passive: rides along with any run (`--setpiece-test=lift`): largest one-tick speed change of the deck
##     Vesk stands on, per second, with the Tow Line's phase. Prints as it goes.
var L: Node
var P: CharacterBody3D
var mode := ""
var only: Array = []
var shot := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 2000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ride495-hit"):
			mode = "hit"
			if a.contains("="): only = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--ride495-shot="): mode = "shot"; shot = a.substr(15)
		elif a.begins_with("--ride495-wait"): mode = "wait"
		elif a == "--ride495-log": mode = "log"
	_run.call_deferred()

func _row(s: String) -> void: print("[ride495] ", s)
func _ticks(n: int) -> void:
	for k in n: await get_tree().physics_frame
static func name_of(m: Dictionary) -> String: return str(m.id) if str(m.id) != "" else "causeway_slider"
static func size_of(m: Dictionary) -> Vector3:
	for c in (m.body as Node).get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3(4, 0.6, 4)

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	L = Game.level; P = Game.player
	if mode == "log": return
	if mode == "shot": get_viewport().disable_3d = true      # (software rendering: draw only the stills)
	await _ticks(1500)
	Game.input_locked = false
	if mode == "hit": await _hit()
	elif mode == "wait": await _wait()
	elif mode == "shot": await _shot()
	_row("done")
	get_tree().quit()

## stills of the junkyard lookout's pods from the side: just leaving its stop, and at top speed
func _shot() -> void:
	var m := {}
	for q in L.movers: if q.id == "junk_lookout": m = q
	var b: Node3D = m.body
	_put(b.global_position + Vector3(0, 0.4, 0))
	var c := Camera3D.new(); L.add_child(c)
	for k in [0.0, 0.25]:
		m.t = float(m.period) * (k + 0.75 if k == 0.0 else 0.0)
		while absf(fposmod(m.t / m.period, 1.0) - k) > 0.01: await get_tree().physics_frame
		c.global_position = b.global_position + Vector3(6.0, 0.9, 3.0); c.look_at(b.global_position + Vector3(0, -0.3, 0)); c.make_current()
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [shot, int(k * 100)])
		for q in b.get_children(): if q is MeshInstance3D: _row("%s %s visible %s layers %d scale.y %.2f" % [q.name, (q as MeshInstance3D).mesh.get_class(), q.is_visible_in_tree(), q.layers, q.scale.y])
		get_viewport().disable_3d = true

func _put(p: Vector3) -> void:
	P.velocity = Vector3.ZERO; P.global_position = p; P.respawn_pos = p
	if P.has_method("reset_physics_interpolation"): P.reset_physics_interpolation()

# ---------------------------------------------------------------- hit
func _hit() -> void:
	var fell := [false]
	Game.player_fell.connect(func(): fell[0] = true)
	for m in L.movers:
		var n := name_of(m)
		if not only.is_empty() and not n in only: continue
		var par := (m.body as Node3D).get_parent() as Node3D
		var ga: Vector3 = par.to_global(m.a); var gb: Vector3 = par.to_global(m.b)
		var h := size_of(m) * 0.5
		# park it out of the way at each end in turn while the floor is searched
		m.powered = false
		var spots: Array = []
		var lo := ga.min(gb) - h - Vector3(0.4, 0, 0.4); var hi := ga.max(gb) + h + Vector3(0.4, 0, 0.4)
		if n == "cargo_lift":      # only its two docks (the flight between is open sky)
			for e in [ga, gb]: _grid(m, e - h - Vector3(0.4, 0, 0.4), e + h + Vector3(0.4, 0, 0.4), e.y + h.y, spots)
		else:
			for y in ([ga.y, gb.y] if absf(ga.y - gb.y) > 1.0 else [ga.y]): _grid(m, lo, hi, y + h.y, spots)
		_row("== %s: %d floor spots in the way" % [n, spots.size()])
		var bad := 0
		for s: Vector3 in spots:
			m.powered = false
			# start with the deck as far from the spot as its line allows
			var far_b := s.distance_to(gb) > s.distance_to(ga)
			m.t = float(m.period) * (0.5 if far_b else 0.0)
			(m.body as Node3D).position = m.b if far_b else m.a
			await _ticks(3)
			_put(s + Vector3(0, 0.03, 0)); fell[0] = false
			await _ticks(20)
			var p0 := P.global_position; var last := p0
			m.powered = true
			var jump := 0.0; var up := 0.0; var down := 0.0; var push := 0.0; var inside := 0; var rode := 0
			for k in int(float(m.period) * 0.5 * 120.0) + 60:
				await get_tree().physics_frame
				var d := P.global_position - last; last = P.global_position
				var pv := P.get_platform_velocity() / 120.0
				jump = maxf(jump, (d - pv).length())
				var r := P.global_position - (m.body as Node3D).global_position
				up = maxf(up, P.global_position.y - p0.y); down = minf(down, P.global_position.y - p0.y)
				push = maxf(push, Vector2(P.global_position.x - p0.x, P.global_position.z - p0.z).length())
				if absf(r.x) < h.x and absf(r.z) < h.z:
					if absf(r.y - h.y) < 0.06: rode += 1
					elif r.y < h.y - 0.1 and r.y > -h.y - 1.6: inside += 1
				if fell[0]: break
			var why := []
			if fell[0]: why.append("FELL")
			if jump > 0.25: why.append("THROWN %.2f" % jump)
			if inside > 6: why.append("IN DECK %d ticks" % inside)
			if push > 1.0 and rode < 6: why.append("SHOVED %.1f m" % push)
			if down < -0.3 and not fell[0]: why.append("DROPPED %.1f" % down)
			if not why.is_empty(): bad += 1
			_row("  %s %s push %.2f up %.2f down %.2f rode %d  %s" % ["BAD" if why.size() else "ok ", s.snapped(Vector3.ONE * 0.1), push, up, down, rode, ", ".join(why)])
		_row("== %s: %d of %d bad" % [n, bad, spots.size()])
		m.powered = true

func _grid(m: Dictionary, lo: Vector3, hi: Vector3, top: float, out: Array) -> void:
	var ss := P.get_world_3d().direct_space_state
	var st := 1.7 if maxf(hi.x - lo.x, hi.z - lo.z) < 12.0 else 3.4      # a long line gets a coarser grid
	var nx := maxi(2, int(ceilf((hi.x - lo.x) / minf(st, 2.6)))); var nz := maxi(2, int(ceilf((hi.z - lo.z) / st)))
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.5
	for i in nx + 1:
		for j in nz + 1:
			var x := lerpf(lo.x, hi.x, float(i) / nx); var z := lerpf(lo.z, hi.z, float(j) / nz)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, top + 1.0, z), Vector3(x, top - 2.5, z), 1)
			q.exclude = [P.get_rid(), (m.body as CollisionObject3D).get_rid()]
			var hh := ss.intersect_ray(q)
			if hh.is_empty() or hh.normal.y < 0.8: continue
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.collision_mask = 1; sq.exclude = q.exclude
			sq.transform = Transform3D(Basis(), (hh.position as Vector3) + Vector3(0, 0.9, 0))
			if ss.intersect_shape(sq, 1).is_empty(): out.append(hh.position)

# ---------------------------------------------------------------- wait
func _wait() -> void:
	var m := {}
	for q in L.movers: if q.id == "cargo_lift": m = q
	var par := (m.body as Node3D).get_parent() as Node3D
	var h := size_of(m) * 0.5
	if not m.powered: L.power("cargo_lift")
	for end in ["a", "b"]:
		var dock: Vector3 = par.to_global(m[end])
		# a floor spot beside the dock
		var at := Vector3.INF
		var ss := P.get_world_3d().direct_space_state
		for r in [4.0, 5.0, 6.0]:
			for k in 16:
				var q0 := dock + Vector3(sin(k * TAU / 16), 0, cos(k * TAU / 16)) * float(r)
				var hh := ss.intersect_ray(PhysicsRayQueryParameters3D.create(q0 + Vector3(0, 1.8, 0), q0 + Vector3(0, -0.6, 0), 1))
				if not hh.is_empty() and hh.normal.y > 0.8 and absf(hh.position.y - dock.y - h.y) < 0.3: at = hh.position; break
			if at != Vector3.INF: break
		var ws: Array = []; var stay: Array = []
		for k in 8:
			_put(at + Vector3(0, 0.05, 0))
			m.powered = false; await _ticks(3)
			m.t = float(m.period) * (k + 0.5) / 8.0
			(m.body as Node3D).position = (m.a as Vector3).lerp(m.b, 0.5 - 0.5 * cos(TAU * (k + 0.5) / 8.0))
			m.powered = true
			await _ticks(2)
			var w := 0.0; var s := 0.0; var last: Vector3 = (m.body as Node3D).global_position; var got := false
			for i in 120 * 50:
				await get_tree().physics_frame
				var bp: Vector3 = (m.body as Node3D).global_position
				var v := (bp - last).length() * 120.0; last = bp
				var here := bp.distance_to(dock) < 0.35
				if not got:
					w += 1.0 / 120.0
					if here and v < 1.5: got = true
				elif here and v < 0.5:
					s += 1.0 / 120.0
					if s > 5.0: break
				elif not here: break
			ws.append(snappedf(w, 0.1)); stay.append(snappedf(s, 0.1))
		var tot := 0.0
		for x in ws: tot += x
		_row("wait at %s (%s): mean %.1f max %.1f s  %s ; then stays (5 = as long as he waits) %s" % [end, at.snapped(Vector3.ONE * 0.1), tot / ws.size(), ws.max(), ws, stay])

		# aboard: leaves after, trip, stays on arrival with him still on it, top speed, largest one-tick speed change
		_put((m.body as Node3D).global_position + Vector3(0, h.y + 0.05, 0))
		var t := 0.0; var go := -1.0; var arr := -1.0; var back := -1.0; var top := 0.0; var dvm := 0.0
		var lp: Vector3 = (m.body as Node3D).global_position; var lv := 0.0
		var other: Vector3 = par.to_global(m["b" if end == "a" else "a"])
		for i in 120 * 45:
			await get_tree().physics_frame
			t += 1.0 / 120.0
			var bp: Vector3 = (m.body as Node3D).global_position
			var v := (bp - lp).length() * 120.0; lp = bp
			top = maxf(top, v); dvm = maxf(dvm, absf(v - lv)); lv = v
			if go < 0.0 and bp.distance_to(dock) > 0.1: go = t
			if go >= 0.0 and arr < 0.0 and bp.distance_to(other) < 0.05: arr = t
			if arr >= 0.0 and bp.distance_to(other) > 0.1: back = t; break
		_row("aboard at %s: leaves after %.1f s, trip %.1f s, stays %.1f s, top %.2f m/s, largest one-tick change %.2f m/s" % [end, go, arr - go, back - arr, top, dvm])

# ---------------------------------------------------------------- log
var _last := {}
var _lv := {}
var _acc := {}
var _n := 0
var _off0 := Vector3.INF
func _physics_process(dt: float) -> void:
	if mode != "log" or L == null: return
	_n += 1
	for m in L.movers:
		var id := name_of(m)
		var b: Node3D = m.body
		if _last.has(id):
			var v: Vector3 = (b.global_position - (_last[id] as Vector3)) / dt
			if _lv.has(id):
				var dv := (v - (_lv[id] as Vector3)).length()
				var h := size_of(m) * 0.5
				var r := P.global_position - b.global_position
				var aboard := absf(r.x) < h.x + 0.3 and absf(r.z) < h.z + 0.3 and r.y > 0.0 and r.y < 3.5
				if aboard:
					var e: Dictionary = _acc.get_or_add(id, { dv = 0.0, n = 0, ph = "", top = 0.0 })
					if dv > e.dv: e.dv = dv; e.ph = _phase()
					e.top = maxf(e.top, v.length()); e.n += 1
					if dv > 0.8: _row("JOLT %s tick %d phase %s dv %.2f m/s (%.2f -> %.2f)" % [id, _n, _phase(), dv, (_lv[id] as Vector3).length(), v.length()])
			_lv[id] = v
		_last[id] = b.global_position
	if _n % 240 == 0:
		for id in _acc: _row("aboard %s: top %.1f m/s, biggest one-tick change %.2f m/s in phase %s" % [id, _acc[id].top, _acc[id].dv, _acc[id].ph])
		_acc.clear()

var _sp: Node
func _phase() -> String:
	if _sp == null:
		for c in Game.main.get_children(): if "lift_m" in c and "run" in c: _sp = c
	return str(_sp.run.get("phase", "-")) if _sp else "-"
