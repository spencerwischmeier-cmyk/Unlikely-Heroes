extends Node
## craft452 logger (headless or xvfb): `--craft452-log=<tsv>` [`--craft452-secs=N` stop after N s of play].
## Logs every moving sky craft: the panic traffic's sky cars (panic/traffic.gd `cars`, a MultiMesh), and every other
## moving thing big enough to be a craft, found by a census every 15 s (top-most Node3D that moved 1 m+ in half a
## second, meshes 3 m+ across; not bots, people, birds, Vesk or Dodger): ships taking off, airship lanes, blimps,
## life70's cars, the evac shuttle, route airships...
## Per craft, while it is within 450 m of the lens: frames, and counts of
##   SNAP     a jump in one frame over 4x its usual step (and over 3 m): a teleport / lane wrap
##   REVERSE  heading turned more than 120 deg within 0.25 s while moving
##   FLAT     turning hard (sideways acceleration over 3 m/s2) with less than 2 deg of bank
##   INSIDE   its centre inside something solid: sky208's box list of solid things, or a collider (physics point test)
##   NEAR     closer than half the two craft's sizes to another craft (sampled every 10 frames)
##   POP      shown or hidden from one frame to the next within 300 m and on screen (not a fade)
##   START    a ship's first frame: the gap down to the floor under it, and whether that is on screen
## Summary rows per craft at the end; `--craft452-trace=<substr>` prints one craft's per-frame row.
var out := ""
var secs := 1e9
var crafts := {}     # id -> state dict
var t := 0.0
var _census_t := 3.0
var _frame := 0
var _sky208: Node = null
var _traffic: Node = null
var _q := PhysicsPointQueryParameters3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var trace := ""
var _skip_ids := {}
var _boxes: Array = []      # sky208's solid boxes, 0.5 m in (made once it has gathered them)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--craft452-log="): out = a.get_slice("=", 1)
		if a.begins_with("--craft452-secs="): secs = float(a.get_slice("=", 1))
		if a.begins_with("--craft452-trace="): trace = a.get_slice("=", 1)
	_q.collision_mask = 0xFFFFFFFF
	_rq.collision_mask = 1
	get_tree().root.tree_exiting.connect(_write)

func _size(n: Node3D) -> float:
	var best := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var ab: AABB = (m.global_transform * m.mesh.get_aabb()).abs()
		best = maxf(best, ab.size.length())
	if n is MeshInstance3D and (n as MeshInstance3D).mesh: best = maxf(best, ((n as MeshInstance3D).global_transform * (n as MeshInstance3D).mesh.get_aabb()).abs().size.length())
	return best

func _excluded(n: Node) -> bool:
	if n.is_in_group("bots") or n.is_in_group("people"): return true
	var o := n
	while o and o != Game.level:
		if o == Game.player: return true
		var nm := String(o.name)
		if nm.begins_with("Dodger") or nm.begins_with("Crowd") or nm.contains("Bird") or nm.contains("Pigeon") or nm.contains("Gull") or nm.begins_with("Life163") or nm.begins_with("Camera") or nm.contains("Cutscene") or nm.contains("MovieSet"): return true
		o = o.get_parent()
	return false

func _census() -> void:
	var L = Game.level
	if L == null: return
	var nodes := L.find_children("*", "Node3D", true, false)
	var p0 := {}
	for n in nodes:
		var n3 := n as Node3D
		if not n3.is_visible_in_tree(): continue
		p0[n3] = n3.global_position
	await get_tree().create_timer(0.5, true, false, true).timeout
	var moved := {}
	for n in p0:
		if not is_instance_valid(n): continue
		if (n as Node3D).global_position.distance_to(p0[n]) > 1.0: moved[n] = true
	for n in moved:
		if not is_instance_valid(n): continue
		var par: Node = (n as Node).get_parent()
		if moved.has(par): continue          # its parent moved it
		var id := "node:%s" % str((n as Node).get_path()).trim_prefix("/root/Main/Level/")
		if crafts.has(id) or _skip_ids.has(id): continue
		if _excluded(n) or n is Camera3D or n is Light3D or n is GPUParticles3D or n is CPUParticles3D:
			_skip_ids[id] = true; continue
		var sz := _size(n)
		var nm := id.to_lower()
		var fixed := n is AnimatableBody3D or n is StaticBody3D
		for w in ["gate", "lift", "beam", "bridge", "trolley", "yardlife", "pallet", "worldbeyond", "below84", "sea"]: if nm.contains(w): fixed = true
		if sz < 3.0 or sz > 200.0 or fixed:
			_skip_ids[id] = true; continue
		crafts[id] = _new(id, n, sz)

func _new(id: String, n, sz: float) -> Dictionary:
	return { id = id, n = n, size = sz, frames = 0, snap = 0, snapv = 0, reverse = 0, flat = 0, turning = 0, inside_box = 0, inside_col = 0,
		near = 0, pop = 0, start = "", last = Vector3.INF, lastvis = false, v = Vector3.ZERO, vh = [], steps = [], dmin = 1e9,
		maxjump = 0.0, inside_what = "", near_who = "", banks = 0.0 }

func _process(dt: float) -> void:
	if Game.level == null or not is_instance_valid(Game.level): return
	t += dt; _frame += 1
	if t > secs:
		_write(); get_tree().quit(); return
	_census_t -= dt
	if _census_t <= 0.0:
		_census_t = 15.0
		_census()
	if _traffic == null or not is_instance_valid(_traffic):
		for n in Game.level.find_children("*", "Node3D", true, false):
			if n.get_script() and String(n.get_script().resource_path).ends_with("panic/traffic.gd"): _traffic = n; break
	if _sky208 == null:
		for n in Game.level.get_children():
			if n.get_script() and String(n.get_script().resource_path).ends_with("sky208/sky208.gd"): _sky208 = n; break
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var space := get_viewport().world_3d.direct_space_state
	# traffic cars
	if _traffic and is_instance_valid(_traffic):
		var cars: Array = _traffic.get("cars")
		for i in cars.size():
			var c: Dictionary = cars[i]
			var id := "car:%d" % i
			if not crafts.has(id): crafts[id] = _new(id, null, 5.5)
			var xf := Transform3D(Basis(), c.pos)
			if c.mode == "lane": xf = _traffic._lane_xf(c)
			_step(crafts[id], xf, c.mode != "down", dt, cam, cp, space)
	var keys := crafts.keys()
	for id in keys:
		var s: Dictionary = crafts[id]
		if s.n == null: continue
		if not is_instance_valid(s.n):
			crafts[id].gone = true; s.n = null; continue
		var n := s.n as Node3D
		_step(s, n.get_global_transform_interpolated(), n.is_visible_in_tree(), dt, cam, cp, space)
	if _frame % 10 == 0: _spacing(cp)

func _on_screen(cam: Camera3D, p: Vector3) -> bool:
	if cam.is_position_behind(p): return false
	return get_viewport().get_visible_rect().has_point(cam.unproject_position(p))

func _step(s: Dictionary, xf: Transform3D, vis: bool, dt: float, cam: Camera3D, cp: Vector3, space) -> void:
	var p := xf.origin
	s.xf = xf
	var d := p.distance_to(cp)
	var near := d < 450.0
	var scl := xf.basis.get_scale().x
	var shown := vis and scl > 0.02 and p.y > -1500.0
	if near and shown != s.lastvis and d < 300.0 and _on_screen(cam, p) and (s.last as Vector3) != Vector3.INF:
		s.pop += 1
	if shown and not s.lastvis and s.start == "" and s.n != null:
		_rq.from = p; _rq.to = p - Vector3(0, 60, 0); _rq.exclude = []
		var h = space.intersect_ray(_rq)
		s.start = "%s gap %s %s d %.0f" % [str(p.snapped(Vector3.ONE)), ("%.1f" % (p.y - (h.position as Vector3).y)) if h else "-", "on_screen" if _on_screen(cam, p) else "off_screen", d]
	s.lastvis = shown
	if not shown:
		s.last = Vector3.INF; return
	if s.last == Vector3.INF:
		s.last = p; return
	var step := (p - (s.last as Vector3)).length()
	var v := (p - (s.last as Vector3)) / maxf(dt, 0.0001)
	var prev: Vector3 = s.last
	s.last = p
	if not near: return
	s.frames += 1
	s.dmin = minf(s.dmin, d)
	var steps: Array = s.steps
	steps.append(step); if steps.size() > 60: steps.pop_front()
	var med := 0.0
	if steps.size() > 10:
		var ss := steps.duplicate(); ss.sort(); med = ss[ss.size() / 2]
		if step > maxf(4.0 * med, 3.0):
			s.snap += 1; s.maxjump = maxf(s.maxjump, step)
			# seen: either end of the jump in view and within 600 m
			if (_on_screen(cam, p) and d < 600.0) or (_on_screen(cam, prev) and prev.distance_to(cp) < 600.0): s.snapv += 1
	var vh: Array = s.vh
	vh.append([t, v]); while vh.size() > 0 and t - vh[0][0] > 0.25: vh.pop_front()
	if v.length() > 2.0 and vh.size() > 2:
		var v0: Vector3 = vh[0][1]
		if v0.length() > 2.0 and v0.normalized().dot(v.normalized()) < -0.5: s.reverse += 1; vh.clear()
	# turning: sideways acceleration vs bank
	if vh.size() > 2:
		var va: Vector3 = vh[0][1]; var tv: float = t - vh[0][0]
		var hv := Vector3(v.x, 0, v.z); var ha := Vector3(va.x, 0, va.z)
		if hv.length() > 3.0 and ha.length() > 3.0 and tv > 0.05:
			var turn := ha.normalized().signed_angle_to(hv.normalized(), Vector3.UP) / tv
			var lat := absf(turn) * hv.length()
			if lat > 3.0:
				s.turning += 1
				var up := xf.basis.y.normalized()
				var fw := hv.normalized()
				var side := fw.cross(Vector3.UP).normalized()
				var bank := rad_to_deg(asin(clampf(up.dot(side), -1.0, 1.0)))
				s.banks += absf(bank)
				if absf(bank) < 2.0: s.flat += 1
	# inside solid things
	if _sky208 and is_instance_valid(_sky208) and _boxes.is_empty() and bool(_sky208.get("stats").get("ready", false)):
		for b in load("res://scripts/level/craft452/craft452.gd").real_boxes(Game.level, _sky208.get("boxes")):
			var bb := (b as AABB).abs()
			if bb.size.x > 1.2 and bb.size.y > 1.2 and bb.size.z > 1.2: _boxes.append(bb.grow(-0.5))
	for bb in _boxes:
		if (bb as AABB).has_point(p): s.inside_box += 1; s.inside_what = str(bb); break
	_q.position = p
	var hits = space.intersect_point(_q, 4)
	for h in hits:
		var co = h.collider
		if co == null or (s.n != null and (co == s.n or (s.n as Node).is_ancestor_of(co))): continue
		s.inside_col += 1; s.inside_what = str(co.get_path()).trim_prefix("/root/Main/Level/") if co is Node else "?"; break
	if trace != "" and String(s.id).contains(trace):
		print("[craft452tr] %s %.2f p %s step %.2f med %.2f v %.1f vis %s" % [s.id, t, p.snapped(Vector3.ONE * 0.1), step, med, v.length(), shown])

func _spacing(cp: Vector3) -> void:
	var live: Array = []
	for id in crafts:
		var s: Dictionary = crafts[id]
		if s.lastvis and (s.last as Vector3) != Vector3.INF and (s.last as Vector3).distance_to(cp) < 450.0: live.append(s)
	for i in live.size():
		for j in range(i + 1, live.size()):
			var a: Dictionary = live[i]; var b: Dictionary = live[j]
			var dd := (a.last as Vector3).distance_to(b.last)
			var hit: bool = dd < 0.5 * float(a.size + b.size) * 0.6
			if String(a.id).begins_with("car:") and String(b.id).begins_with("car:") and a.has("xf"):
				# two sky cars: overlapping bodies (5.2 m long, ~2 m wide, ~1.3 m tall), in car a's own frame
				var r: Vector3 = (b.last as Vector3) - (a.last as Vector3)
				var bs: Basis = (a.xf as Transform3D).basis.orthonormalized()
				hit = absf(r.dot(bs.z)) < 4.6 and absf(r.dot(bs.x)) < 2.0 and absf(r.dot(bs.y)) < 1.3
			if hit:
				a.near += 1; b.near += 1; a.near_who = b.id; b.near_who = a.id

var _written := false
func _write() -> void:
	if _written or out == "": return
	_written = true
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("craft\tsize\tframes\tdmin\tsnap\tsnapv\tmaxjump\treverse\tturning\tflat\tmean_bank\tinside_box\tinside_col\tinside_what\tnear\tnear_who\tpop\tstart\n")
	for id in crafts:
		var s: Dictionary = crafts[id]
		if s.frames == 0 and s.start == "": continue
		f.store_string("%s\t%.1f\t%d\t%.0f\t%d\t%d\t%.1f\t%d\t%d\t%d\t%.1f\t%d\t%d\t%s\t%d\t%s\t%d\t%s\n" % [id, s.size, s.frames, s.dmin, s.snap, s.snapv, s.maxjump, s.reverse, s.turning, s.flat, s.banks / maxf(s.turning, 1), s.inside_box, s.inside_col, s.inside_what, s.near, s.near_who, s.pop, s.start])
	f.close()
	print("[craft452] wrote %d crafts to %s" % [crafts.size(), out])
