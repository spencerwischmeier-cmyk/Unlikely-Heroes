extends Node
## marker369 probe (`--marker369-probe[=file]`). Run under xvfb, GL compat with `--draw309-pc` (the PC tier's nodes),
## with `--fixed-fps N` before `--` to stand in for an N Hz screen (physics stays at 120 Hz):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 240 \
##     -- --no-title --no-cutscenes --no-bots --draw309-pc --marker369-probe=/tmp/m.txt
## Phases:
##  TRACK  (~2 s of game time) the camera sways left/right across the objective (peak 2 rad/s, a brisk mouse pan) while
##         Vesk runs at it. Every drawn frame, after everything has run (a deferred call from the last _process, after the HUD's deferred redraws), it projects
##         each marker's target with the camera pose the frame is drawn with and the target's DRAWN position, and
##         compares with where the marker is drawn:
##           objective  the HUD objective marker (hud.wp_pos) vs the objective point (forced on with wayfinding's hud_always)
##           mark       Dodger Ping's corner brackets, put on Vesk as a stand-in bot (dodger_ping._draw_mark's maths)
##         per series: mean / p95 error in px and shake = mean frame-to-frame change of the error (px; 0 = glued on).
##  MOVES  the same frames: every 3D marker node (Dodger Ping rings and trail dots, wayfinding beacons, glow/glint/marker/
##         beam/ring/hint/arrow/pin named meshes, every Label3D, float text) whose pose changes outside the physics
##         ticks while the node is physics-interpolated: the engine draws such a node at its last-tick pose, so it moves
##         in 120 Hz steps (and a frame late) on a faster screen. IDLEMOVE lines (frames moved this way / frames seen).
##  PLACE  every story zone's beacon spot (zone centre, way-ins, switches): the floor under the ring, whether the gem
##         sits inside a collider, what the shaft runs into overhead; Dodger Ping's trail from the previous goal laid for
##         real (dodger_ping._lay_trail, ping273 route): dots inside colliders or hanging over nothing.
##  PINS   at every goal spot, a real Ping reveal (dodger_ping._reveal) and 4 camera yaws: how many find/crate pins
##         overlap each other (and the objective marker) on screen.
## Options: `--marker369-at=<s>` (default 14), `--marker369-only=track|place|pins` (comma list).
const M := preload("res://scripts/level/marker369/marker369.gd")
const NAMES := ["glow", "glint", "marker", "beam", "ring", "hint", "arrow", "pin", "ping", "beacon", "sparkle", "halo", "trail"]
var L
var out := ""
var at := 14.0
var only := ["track", "place", "pins"]
var lines: PackedStringArray = []
var t := 0.0
var started := false
var dp: Node = null
var wf: Node = null
var hud: Node = null
# TRACK
var tracking := false
var tf := 0
var t_frames := 480
var yaw0 := 0.0
var ser := {}            # name -> Array of Vector2 errors (INF = not drawn this frame)
var cands: Array = []    # Node3D
var tick := {}           # id -> Transform3D at the end of the last physics tick
var moved := {}          # id -> [idle moves, frames seen, path, interp]
var phys: Node
var _last_edge := true
var _edge_t := 0.0

class Phys extends Node:
	var o
	func _physics_process(_dt: float) -> void: o._snap()

func _ready() -> void:
	L = get_parent()
	process_priority = 2000000000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--marker369-probe="): out = a.substr(18)
		if a.begins_with("--marker369-at="): at = a.substr(15).to_float()
		if a.begins_with("--marker369-only="): only = Array(a.substr(17).split(","))
	phys = Phys.new(); phys.o = self; phys.process_physics_priority = 2000000000; add_child(phys)

func _p(s: String) -> void:
	print("[marker369] " + s); lines.append(s)

func _process(dt: float) -> void:
	if Game.player == null or Game.main == null: return
	t += dt
	if not started:
		get_viewport().disable_3d = true      # projections need no picture: skip drawing the level (software GL)
		if t < at: return
		started = true
		_run.call_deferred()
	if tracking:
		_measure.call_deferred()      # after the HUD's own deferred redraws (queued earlier this frame): the drawn spot
		Input.action_press("move_forward")
		if Game.cam: Game.cam.yaw = yaw0 + 0.5 * sin(4.0 * (tf * dt))

func _find_systems() -> void:
	for n in get_tree().root.find_children("*", "Node", true, false):
		var s = n.get_script()
		if s == null: continue
		var p := String(s.resource_path)
		if p.ends_with("systems/dodger_ping.gd"): dp = n
		elif p.ends_with("systems/wayfinding.gd"): wf = n
	hud = Game.hud

func _run() -> void:
	_find_systems()
	var fps := roundi(1.0 / get_process_delta_time())
	_p("fps %d physics %d Hz interp %s tier %s marker369 %s track %s; ping %s wayfinding %s" % [fps, Engine.physics_ticks_per_second,
		get_tree().physics_interpolation, M.Device.tier(), M.ON, M.TRACK, dp != null, wf != null])
	if "track" in only: await _track(fps)
	if "place" in only: await _place()
	if "pins" in only: await _pins()
	_finish()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

# ---------------------------------------------------------------- TRACK + MOVES
func _track(fps: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if wf: wf.hud_always = true
	var w = hud._objective_world() if hud else null
	if w == null or cam == null: _p("TRACK skipped: no objective / camera"); return
	# face the objective: try 16 yaws, keep the one that puts it nearest the middle of the screen
	var best := INF
	for i in 16:
		Game.cam.yaw = TAU * i / 16.0
		await _wait(2)
		if cam.is_position_behind(w): continue
		var d := (cam.unproject_position(w) - get_viewport().get_visible_rect().size * 0.5).length()
		if d < best: best = d; yaw0 = Game.cam.yaw
	Game.cam.yaw = yaw0
	await _wait(6)
	# Dodger Ping: unlocked and charged, a real ping (rings, reveals), a trail, a mark on Vesk as a stand-in bot
	if dp:
		dp.unlocked = true; dp.charge = dp.MAX
		dp._ping()
		dp._lay_trail(Game.player.global_position)
		dp.marks.append({ node = Game.player, t = 999.0, stun = 0.0, born = -1.0 })
	# float text and a damage number (Label3D: listed only)
	var cb = Game.main.get_node_or_null("Combat")
	if cb == null: for n in get_tree().root.find_children("*", "Node", true, false): if n.has_method("damage_number"): cb = n; break
	if cb:
		cb.float_text(Game.player.global_position + Vector3(1, 2.2, 1), "!", Color(1, 0.9, 0.35), 56)
		cb.damage_number(Game.player.global_position + Vector3(-1, 1.6, 1), 12.0, false)
	_cands()
	ser = { objective = [], objective_settled = [], mark = [], mark_old = [] }
	t_frames = 2 * fps
	tf = 0; tracking = true
	while tf < t_frames: await get_tree().process_frame
	tracking = false
	Input.action_release("move_forward")
	_track_report(fps)

func _cands() -> void:
	cands.clear()
	var seen := {}
	var roots: Array = [Game.main]
	for n in Game.main.find_children("*", "Node3D", true, false):
		if seen.has(n.get_instance_id()): continue
		var nm := String(n.name).to_lower()
		var hit := n is Label3D
		if not hit and (n is GeometryInstance3D or n.get_class() == "Node3D"):
			for k in NAMES:
				if nm.contains(k): hit = true; break
			if not hit and dp and n.get_parent() == dp: hit = true
			if not hit and String(n.name).begins_with("WayBeacon"): hit = true
		if not hit: continue
		if n is MultiMeshInstance3D: continue
		seen[n.get_instance_id()] = true
		cands.append(n)
	# finds (washers, pages: their spinning part) and lying drops (pickup261 glint)
	var col: Node = Game.level.get_node_or_null("Collectibles") if Game.level else null
	if col == null and Game.main: col = Game.main.get_node_or_null("Collectibles")
	if col and "items" in col:
		for it in col.items: if is_instance_valid(it.get("spin")) and not seen.has(it.spin.get_instance_id()): seen[it.spin.get_instance_id()] = true; cands.append(it.spin)
	for n in get_tree().root.find_children("*", "Node", true, false):
		if "pickups" in n and n.has_method("damage_number"):
			for pk in n.pickups: if pk is Dictionary and is_instance_valid(pk.get("node")): cands.append(pk.node)
			break
	_p("MOVES candidates %d" % cands.size())

func _snap() -> void:
	if not tracking: return
	for n in cands:
		if is_instance_valid(n) and n.is_inside_tree(): tick[n.get_instance_id()] = (n as Node3D).global_transform

func _measure() -> void:
	if not tracking: return
	tf += 1
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var cx: Transform3D = cam.get_global_transform_interpolated() if cam.is_physics_interpolated_and_enabled() else cam.global_transform
	# the objective marker
	var e := Vector2.INF
	var w = hud._objective_world() if hud else null
	if w != null and hud.wp_a > 0.95 and not hud.wp_edge and not cam.is_position_behind(w):
		e = hud.wp_pos - _proj(cam, cx, w, vs)
	ser.objective.append(e)
	# settled: on screen for over 0.25 s (outside the short glide in from the screen-edge pin)
	var edge: bool = hud.wp_edge if hud else true
	if edge != _last_edge: _edge_t = 0.0
	_last_edge = edge
	_edge_t += get_process_delta_time()
	ser.objective_settled.append(e if _edge_t > 0.25 else Vector2.INF)
	# the Ping bracket on Vesk: what _draw_mark draws (its own maths) vs Vesk's drawn point
	var pl: Node3D = Game.player
	var c: Vector3 = pl.center() if pl.has_method("center") else pl.global_position + Vector3(0, 0.8, 0)
	var dc: Vector3 = c + ((pl.get_global_transform_interpolated().origin - pl.global_position) if pl.is_physics_interpolated_and_enabled() else Vector3.ZERO)
	var truth := _proj(cam, cx, dc, vs)
	ser.mark.append(cam.unproject_position(M.at(pl, c)) - truth)
	ser.mark_old.append(cam.unproject_position(c) - truth)
	# 3D markers moved outside the ticks while interpolated
	for n in cands:
		if not is_instance_valid(n) or not n.is_inside_tree() or not (n as Node3D).is_visible_in_tree(): continue
		var id: int = n.get_instance_id()
		var r: Array = moved.get(id, [0, 0, str(n.get_path()), false])
		r[1] += 1
		var interp: bool = (n as Node3D).is_physics_interpolated_and_enabled()
		r[3] = interp
		if interp and tick.has(id) and not _same((n as Node3D).global_transform, tick[id]): r[0] += 1
		moved[id] = r

static func _same(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin) < 0.0005 and (a.basis.x - b.basis.x).length() < 0.0005 and (a.basis.y - b.basis.y).length() < 0.0005 and (a.basis.z - b.basis.z).length() < 0.0005

## a world point on screen, projected with the transform the frame is drawn with
static func _proj(cam: Camera3D, cx: Transform3D, p: Vector3, vs: Vector2) -> Vector2:
	var v: Vector3 = cx.affine_inverse() * p
	var cl: Vector4 = cam.get_camera_projection() * Vector4(v.x, v.y, v.z, 1.0)
	if absf(cl.w) < 1e-6: return Vector2.INF
	return Vector2((cl.x / cl.w * 0.5 + 0.5) * vs.x, (1.0 - (cl.y / cl.w * 0.5 + 0.5)) * vs.y)

func _track_report(fps: int) -> void:
	for k in ser:
		var h: Array = ser[k]
		var errs := PackedFloat32Array(); var shake := 0.0; var sn := 0
		for i in h.size():
			if h[i] == Vector2.INF: continue
			errs.append((h[i] as Vector2).length())
			if i > 0 and h[i - 1] != Vector2.INF: shake += ((h[i] as Vector2) - (h[i - 1] as Vector2)).length(); sn += 1
		if errs.size() < 10: _p("TRACK %d fps %-17s drawn frames %d (too few)" % [fps, k, errs.size()]); continue
		var s := Array(errs); s.sort()
		var mean := 0.0
		for x in s: mean += x
		_p("TRACK %d fps %-17s frames %4d  mean %6.1f px  p95 %6.1f px  max %6.1f px  shake %5.2f px/frame" % [fps, k, s.size(), mean / s.size(), s[int(s.size() * 0.95)], s[-1], shake / maxi(sn, 1)])
	var bad := 0
	for id in moved:
		var r: Array = moved[id]
		if r[0] > 0:
			bad += 1
			_p("IDLEMOVE %4d/%4d interp %s  %s" % [r[0], r[1], r[3], r[2]])
	_p("MOVES %d of %d seen marker nodes moved between ticks while interpolated" % [bad, moved.size()])
	# Label3D markers: list only
	var lab := {}
	for n in Game.main.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.billboard == BaseMaterial3D.BILLBOARD_DISABLED and not l.no_depth_test: continue
		var key := "%s (%s)" % [String(l.get_parent().name).rstrip("0123456789"), "billboard" if l.billboard != 0 else "flat"] + (" no_depth" if l.no_depth_test else "") + (" fixed" if l.fixed_size else "")
		lab[key] = int(lab.get(key, 0)) + 1
	for k in lab: _p("LABEL3D %3d  %s" % [lab[k], k])

# ---------------------------------------------------------------- PLACE
func _goal_spots() -> Array:
	var st = Game.story
	var outl := []
	if st == null or not "zones" in st: return outl
	for i in st.zones.size():
		var z: Dictionary = st.zones[i]
		if not z.has("rect"): continue
		var g: Vector3 = wf._zone_goal(z) if wf else Vector3(z.rect.get_center().x, float(z.get("y", 0.0)), z.rect.get_center().y)
		for v in (wf.VIA.get(z.get("id", ""), []) if wf else []): outl.append({ zone = z.get("id", "?"), kind = "via", pos = v, i = i })
		outl.append({ zone = z.get("id", "?"), kind = String(z.get("kind", "")), pos = g, i = i })
		for sw in z.get("switches", []):
			if sw is Dictionary and sw.has("pos"): outl.append({ zone = z.get("id", "?"), kind = "switch", pos = sw.pos, i = i })
	return outl

func _place() -> void:
	var space: PhysicsDirectSpaceState3D = (L as Node3D).get_world_3d().direct_space_state
	var spots := _goal_spots()
	var ex: Array = [Game.player.get_rid()]
	var sph := SphereShape3D.new()
	var bad := 0
	for s in spots:
		var g0: Vector3 = s.pos
		var g: Vector3 = M.beacon_spot(g0, s.kind == "switch")    # where the beacon is stood (marker369 on: moved out of props)
		# floor under the ground ring (ring at +0.12 m)
		var q := PhysicsRayQueryParameters3D.create(g + Vector3(0, 2.5, 0), g - Vector3(0, 12, 0), 1); q.exclude = ex
		var h := space.intersect_ray(q)
		var gap := (g.y + 0.12) - float(h.position.y) if not h.is_empty() else INF
		# the gem (radius 0.6, up to 2x at range) at +3.2..4.2 m
		sph.radius = 0.9
		var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = sph; sq.transform = Transform3D(Basis(), g + Vector3(0, 4.0, 0)); sq.collision_mask = 1; sq.exclude = ex
		var gem_hits := space.intersect_shape(sq, 4)
		var gem_in := ""
		for gh in gem_hits: gem_in += _nm(gh.collider) + " "
		# the ring (r 1.7 m) at floor height: what it cuts through (a box 3.4 x 0.3 x 3.4 just above the floor)
		var bx := BoxShape3D.new(); bx.size = Vector3(3.2, 0.25, 3.2)
		var rq := PhysicsShapeQueryParameters3D.new(); rq.shape = bx; rq.transform = Transform3D(Basis(), g + Vector3(0, 0.3, 0)); rq.collision_mask = 1; rq.exclude = ex
		var ring_in := ""
		for rh in space.intersect_shape(rq, 4): ring_in += _nm(rh.collider) + " "
		# overhead: the shaft (34 m) runs into a roof?
		var uq := PhysicsRayQueryParameters3D.create(g + Vector3(0, 0.6, 0), g + Vector3(0, 34, 0), 1); uq.exclude = ex; uq.hit_from_inside = false
		var uh := space.intersect_ray(uq)
		var roof := float(uh.position.y) - g.y if not uh.is_empty() else -1.0
		var flags := []
		if gap == INF: flags.append("NOFLOOR")
		elif gap < -0.05: flags.append("RING_BURIED")
		elif gap > 0.5: flags.append("RING_FLOATS")
		if gem_in != "": flags.append("GEM_IN")
		if ring_in != "": flags.append("RING_CUTS")
		if roof >= 0.0 and roof < 12.0: flags.append("ROOF")
		if not flags.is_empty() and not (flags.size() == 1 and String(flags[0]).begins_with("MOVED")): bad += 1
		if g != g0: flags.append("MOVED %.1f m" % g.distance_to(g0))
		_p("BEACON %-12s %-8s %s  floor %s  gem %s ring %s roof %s  %s" % [s.zone, s.kind, str(g.snapped(Vector3.ONE * 0.1)),
			("%+.2f" % gap) if gap != INF else "none", gem_in.strip_edges() if gem_in != "" else "-", ring_in.strip_edges() if ring_in != "" else "-",
			("%.1f" % roof) if roof >= 0.0 else "-", " ".join(flags)])
	_p("BEACON %d of %d spots flagged" % [bad, spots.size()])
	# the Ping trail, laid for real from each goal to the next
	if dp == null: return
	# ping273's walk graph bakes after the Ping is unlocked (a few seconds): wait for it, so the trail follows the real route
	var w0 := Time.get_ticks_msec()
	while dp.P273.inst != null and is_instance_valid(dp.P273.inst) and not dp.P273.inst.get("ready_") and Time.get_ticks_msec() - w0 < 400000:
		await _wait(30)
	_p("TRAIL ping273 graph ready %s" % (dp.P273.inst != null and is_instance_valid(dp.P273.inst) and dp.P273.inst.get("ready_")))
	var goals := spots.filter(func(x): return x.kind != "via" and x.kind != "switch")
	var dots_bad := 0; var dots_n := 0
	for i in range(1, goals.size()):
		var from: Vector3 = goals[i - 1].pos + Vector3(0, 0.1, 0)
		var to: Vector3 = goals[i].pos
		if from.distance_to(to) < 8.0: continue
		var route = dp.P273.dots(from, to, dp.TRAIL_DOTS, 2.2, 2.4, true)
		if route is String: route = null
		dp._lay_trail(from, to, route)
		await _wait(1)
		var notes := []
		for k in dp.trail_n:
			var m: Node3D = dp.trail[k]
			var p: Vector3 = m.global_position
			dots_n += 1
			sph.radius = 0.18
			var dq := PhysicsShapeQueryParameters3D.new(); dq.shape = sph; dq.transform = Transform3D(Basis(), p); dq.collision_mask = 1; dq.exclude = ex
			var inside := space.intersect_shape(dq, 1)
			var fq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 6, 0), 1); fq.exclude = ex
			var fh := space.intersect_ray(fq)
			var above := p.y - float(fh.position.y) if not fh.is_empty() else INF
			var f := ""
			if not inside.is_empty(): f = "IN:" + _nm(inside[0].collider)
			elif above == INF or above > 1.2: f = "AIR:%s" % ("none" if above == INF else "%.1f" % above)
			if f != "": notes.append("%d %s %s" % [k, str(p.snapped(Vector3.ONE * 0.1)), f]); dots_bad += 1
		_p("TRAIL %-12s -> %-12s dots %2d route %s  %s" % [goals[i - 1].zone, goals[i].zone, dp.trail_n, route != null, "; ".join(notes) if not notes.is_empty() else "ok"])
		dp.trail_t = 0.0
		for m in dp.trail: m.visible = false
	_p("TRAIL %d of %d dots inside a collider or hanging over nothing" % [dots_bad, dots_n])

## a collider by its first named ancestor (most level bodies are unnamed @StaticBody3D@n)
static func _nm(o) -> String:
	var n: Node = o as Node
	var parts := []
	while n != null and parts.size() < 2:
		if not String(n.name).begins_with("@"): parts.append(String(n.name))
		n = n.get_parent()
	return "/".join(parts) if not parts.is_empty() else String((o as Node).name)

# ---------------------------------------------------------------- PINS
func _pins() -> void:
	if dp == null or hud == null: _p("PINS skipped"); return
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	if wf: wf.hud_always = true
	var spots := _goal_spots().filter(func(x): return x.kind != "switch")
	var tot := 0; var over := 0; var obj_over := 0; var views := 0; var tucks := 0
	for s in spots:
		var g: Vector3 = s.pos
		Game.player.global_position = g + Vector3(0, 0.6, 0); Game.player.velocity = Vector3.ZERO
		Game.player.reset_physics_interpolation()
		await _wait(4)
		dp.reveals.clear()
		dp._reveal(Game.player.global_position + Vector3(0, 1.2, 0))
		for r in dp.reveals: r.born = -1.0; r.t = 99.0
		if dp.reveals.size() < 2: continue
		for yi in 4:
			Game.cam.yaw = TAU * yi / 4.0
			await _wait(3)
			var rects := []
			var n_tuck := 0
			if M.ON and dp.has_method("_pin_layout"):
				for e in dp._pin_layout(cam):
					if not Rect2(Vector2.ZERO, vs).has_point((e[1] as Rect2).get_center()): continue
					if e[2]: n_tuck += 1; continue      # tucked: drawn small behind a nearer pin
					rects.append([e[1], 0.0])
			else:
				for r in dp.reveals:
					if cam.is_position_behind(r.pos): continue
					var sp := cam.unproject_position(r.pos)
					if not Rect2(Vector2.ZERO, vs).has_point(sp): continue
					rects.append([Rect2(sp + Vector2(-22, -46), Vector2(44, 70)), cam.global_position.distance_to(r.pos)])
			tucks += n_tuck
			if rects.size() < 1: continue
			views += 1
			var n_over := 0
			for a in rects.size():
				for b in range(a + 1, rects.size()):
					var ra: Rect2 = rects[a][0]; var rb: Rect2 = rects[b][0]
					var ia := ra.intersection(rb).get_area()
					if ia > 0.25 * minf(ra.get_area(), rb.get_area()): n_over += 1
			var o2 := 0
			if hud.wp_a > 0.5 and not hud.wp_edge:
				var wr := Rect2(hud.wp_pos + Vector2(-28, -32), Vector2(56, 124))
				for rr in rects: if (rr[0] as Rect2).intersects(wr): o2 += 1
			tot += rects.size(); over += n_over; obj_over += o2
			if n_over > 0 or o2 > 0 or n_tuck > 0: _p("PINS %-12s yaw %d  pins %2d  overlapping pairs %d  on the objective marker %d  tucked %d" % [s.zone, yi, rects.size(), n_over, o2, n_tuck])
	_p("PINS %d views, %d full pins drawn, %d overlapping pairs, %d on the objective marker, %d tucked" % [views, tot, over, obj_over, tucks])
	dp.reveals.clear()

func _finish() -> void:
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n"); f.close()
	_p("done")
	get_tree().quit()
