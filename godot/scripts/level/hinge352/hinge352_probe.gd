extends Node
## hinge352 test tool: `--hinge352-probe[=file]` cycles every scripted door/hatch/shutter/gate/lid/lift in level 1, one at
## a time, and logs (one CASE line each, plus a table):
##   travel / time         how far and how long it moved
##   pivot                 rotating parts: how far the best-staying point of its box moved (0 = turns on an edge = a hinge;
##                         half its size = swings round its middle)
##   clip                  world (layer 1) colliders its (2 cm shrunk) box entered while moving that it didn't touch at rest or at the end
##                         (boom bars: the 6 cm hinge end on its post left out); CLIPAT lines say where each one lies
##   gap / ghost           seconds the part still covered its doorway with no collider there (walk-through), and seconds a
##                         collider stood there with the part gone (invisible door)
##   snap                  biggest single-frame step as a share of the travel; start/end = first/last moving frame's step
##                         against the peak (low = eases in/out); back = how far it went the wrong way first or past the end
##   sound                 sounds started near it: offset from first motion (s) and distance from the part (m)
## `--hinge352-only=a,b` (case name prefixes), `--hinge352-wait=s` (default 14). Quits when done.
var args := OS.get_cmdline_user_args()
var out := "user://hinge352.tsv"
var cases: Array = []          # { name, parts: [Node3D], fire: Callable, rot: bool }
var log_lines: PackedStringArray = []
var sounds: Array = []         # [time, Node]
var t0 := 0.0
var cur_name := ""
var gtime := 0.0      # game time (run with --fixed-fps 60 so frames are even)

func _physics_process(dt: float) -> void:
	gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--hinge352-probe", out)
	await get_tree().create_timer(float(_arg("--hinge352-wait", "14")), true, false, true).timeout
	_gather()
	var only := _arg("--hinge352-only").split(",", false)
	if only.size(): cases = cases.filter(func(c): return Array(only).any(func(o): return c.name.begins_with(o)))
	print("[hinge352] %d cases" % cases.size())
	get_tree().node_added.connect(func(n: Node):
		if n is AudioStreamPlayer3D or n is AudioStreamPlayer:
			var rec := [gtime, n, "", Vector3.INF]
			sounds.append(rec)
			(func():
				if is_instance_valid(n):
					rec[2] = String(n.stream.resource_path).get_file().get_basename() if n.stream else "?"
					rec[3] = (n as Node3D).global_position if n is Node3D else Vector3.INF).call_deferred())
	log_lines.append("case\tparts\ttravel\ttime\tpivot\tclip\tgap_s\tghost_s\tsnap\tstart\tend\tback\tsounds")
	for c in cases:
		await _run(c)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for l in log_lines: f.store_line(l)
	f.close()
	print("[hinge352] done -> ", out)
	get_tree().quit()

func _scr(n: Node, tail: String) -> bool:
	return n.get_script() != null and String(n.get_script().resource_path).ends_with(tail)

func _find(tail: String) -> Node:
	for n in get_tree().root.find_children("*", "Node", true, false):
		if _scr(n, tail): return n
	return null

func _gather() -> void:
	var docks := _find("docks/anim.gd")
	if docks:
		for d in docks.doors:
			cases.append({ name = "shutter_" + str(d.id), parts = [d.node], fire = func(): docks.open_door(d), rot = false })
	var yl := _find("yard/yard_life.gd")
	var lvl = Game.level
	if yl:
		for d in yl.doors:
			var id: String = d.id
			var mid: Vector3 = ((d.l as Node3D).global_position + (d.r as Node3D).global_position) * 0.5 + Vector3(0, 1.2, 0)
			# the arena gate is also a red force field (level.gate) that sinks as the doors slide: its colliders are the gate's
			# own, and the field counts as covering the doorway while it stands there
			var fg: Node3D = lvl.gates.get(id) if lvl and "gates" in lvl else null
			var ff: Node3D = null
			if fg:
				for mi in fg.find_children("*", "MeshInstance3D", false, false):
					var lb: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
					if lb.position.x < 0.0 and lb.end.x > 0.0 and lb.position.z < 0.0 and lb.end.z > 0.0 and (ff == null or lb.get_volume() > (ff.transform * (ff as MeshInstance3D).get_aabb()).get_volume()): ff = mi
			cases.append({ name = "yardgate_" + id, parts = [d.l, d.r], fire = func(): if lvl and lvl.has_method("open_gate"): lvl.open_gate(id), rot = false, door = mid, also = fg, cover2 = ff })
		if yl.pen_cages.size():
			cases.append({ name = "pen_cages", parts = yl.pen_cages.map(func(c): return c.door), fire = func(): yl.release_pen(), rot = false })
	if lvl and "gates" in lvl:
		for id in lvl.gates.keys():
			if cases.any(func(c): return c.name == "yardgate_" + str(id)): continue
			var n: Node3D = lvl.gates[id]
			# the doorway at step height, covered by the field itself (the posts stand at the sides)
			var fld: Node3D = null
			for mi in n.find_children("*", "MeshInstance3D", false, false):
				var lb: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
				if lb.position.x < 0.0 and lb.end.x > 0.0 and lb.position.z < 0.0 and lb.end.z > 0.0 and (fld == null or lb.get_volume() > (fld.transform * (fld as MeshInstance3D).get_aabb()).get_volume()): fld = mi
			cases.append({ name = "fieldgate_" + str(id), parts = [n], fire = func(): lvl.open_gate(id), rot = false, door = n.global_position + Vector3(0, 0.3, 0), cover = fld })
	var gl := _find("systems/gadget_locks.gd")
	if gl:
		for lk in gl.locks:
			var door: Node3D = lk.get("door")
			if door == null or not is_instance_valid(door): continue
			var leaf := door.find_child("door", true, false) as Node3D
			if leaf == null: continue
			var id: String = lk.id
			cases.append({ name = "lockdoor_" + id, parts = [leaf], fire = func(): gl.open(id, false), rot = true })
	for n in get_tree().root.find_children("*", "Node", true, false):
		if "caches" in n and n.has_method("_open"):
			for c in n.caches:
				if c.lid and not c.open: cases.append({ name = "cache_" + str(c.id), parts = [c.lid], fire = func(): n._open(c, true), rot = true, block = false })
	var e78 := _find("event78/event78.gd")
	if e78:
		for id in e78.M:
			var m: Dictionary = e78.M[id]
			if id == "valve" and m.get("wheel"): cases.append({ name = "e78_valve", parts = [m.wheel], fire = func(): e78._go_valve(m), rot = true, block = false })
			if id == "bell" and m.get("swing"): cases.append({ name = "e78_bell", parts = [m.swing], fire = func(): e78._go_bell(m), rot = true, block = false })
			if id == "lift" and m.get("car"): cases.append({ name = "e78_lift", parts = [m.car], fire = func(): e78._on_slam(m), rot = false, block = false })
	# --- review fix-back: cargo/pylon lifts, lift doors, lock pad sink, docks crane jibs, swing hooks, fans, small cranks, crank switches
	if lvl and "movers" in lvl:
		for m in lvl.movers:
			var mid: String = m.id if m.id != "" else "mover@%s" % (m.a as Vector3).snapped(Vector3.ONE)
			var half: float = m.period * 0.5
			if not m.powered: cases.append({ name = "lift_" + mid, parts = [m.body], fire = func(): lvl.power(m.id), rot = false, block = false, dur = minf(half + 0.6, 16.0) })
			else: cases.append({ name = "lift_" + mid, parts = [m.body], fire = func(): pass, rot = false, block = false, dur = minf(half, 10.0), cont = true })
			# lift doors: anything door/gate/shutter-named within 5 m of either landing or riding the deck
			for n in get_tree().root.find_children("*", "Node3D", true, false):
				var nm := String(n.name).to_lower()
				if not (nm.contains("door") or nm.contains("gate") or nm.contains("shutter")): continue
				var gp: Vector3 = (n as Node3D).global_position
				if gp.distance_to(m.a) < 5.0 or gp.distance_to(m.b) < 5.0 or m.body.is_ancestor_of(n): print("[hinge352] LIFTDOOR %s near %s: %s" % [n.get_path(), mid, gp.snapped(Vector3.ONE * 0.1)])
			print("[hinge352] LIFT %s a %s b %s period %.1f powered %s" % [mid, (m.a as Vector3).snapped(Vector3.ONE * 0.1), (m.b as Vector3).snapped(Vector3.ONE * 0.1), m.period, m.powered])
	if lvl:
		for n in lvl.get_children():
			if not (n.has_method("_player_in_line") and n.get("mover")): continue
			var mvr: Dictionary = n.get("mv")
			var per2: float = mvr.get("period", 10.0) if mvr else 10.0
			var lid: String = mvr.get("id", "") if mvr else ""
			var need_power: bool = mvr and not mvr.get("powered", true)     # the cargo lift stands until the story powers it
			cases.append({ name = "liftgate_" + String(n.name), parts = [n.arm], fire = (func(): lvl.power(lid)) if need_power else (func(): pass), rot = true, block = false, dur = minf(per2 + 3.0, 34.0), cont = true, bar = n })
	if gl:
		for lk in gl.locks:
			var pad: Node3D = lk.get("pad")
			if pad == null or not is_instance_valid(pad) or pad.get_parent() == null: continue
			var id2: String = lk.id
			cases.append({ name = "lockpad_" + id2, parts = [pad.get_parent()], fire = func(): gl.open(id2, false), rot = false, block = false, padsink = true })
	if docks and "cranes" in docks:
		var i := 0
		for cr in docks.cranes:
			var per: float = TAU / maxf(cr.w, 0.01)
			cases.append({ name = "crane_jib%d" % i, parts = [cr.node], fire = func(): pass, rot = true, block = false, dur = minf(per * 0.5, 9.0), cont = true })
			if cr.hang: cases.append({ name = "crane_hook%d" % i, parts = [cr.hang], fire = func(): pass, rot = true, block = false, dur = minf(per * 0.5, 9.0), cont = true, local = true })
			i += 1
	var jl := _find("junkyard/junk_life.gd")
	if jl:
		var i := 0
		for cr in jl.cranes:
			var per: float = TAU / maxf(cr.speed, 0.01)
			cases.append({ name = "crane_junk%d" % i, parts = [cr.jib], fire = func(): pass, rot = true, block = false, dur = minf(per * 0.5, 9.0), cont = true })
			if cr.hook: cases.append({ name = "crane_junkhook%d" % i, parts = [cr.hook], fire = func(): pass, rot = false, block = false, dur = minf(per * 0.5, 9.0), cont = true, local = true })
			i += 1
	if docks and "cranes" in docks:     # where each slewing jib's base sits against its turning axis (should be on it)
		for cr in docks.cranes: _base_check(cr.node, cr.hang)
	if jl:
		for cr in jl.cranes: _base_check(cr.jib, cr.hook)
	if lvl and "hooks" in lvl:
		var i := 0
		for h in lvl.hooks:
			if i >= 3: break
			cases.append({ name = "swinghook%d" % i, parts = [h.get_meta("ring")], fire = func(): pass, rot = true, block = false, dur = 3.0, cont = true })
			i += 1
	var nf := 0; var nsc := 0
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		var nm := String(n.name).to_lower()
		if nm.begins_with("fan") and nf < 8 and n.get_parent() != null:
			cases.append({ name = "fan%d_%s" % [nf, n.get_parent().name], parts = [n], fire = func(): pass, rot = true, block = false, dur = 1.5, cont = true }); nf += 1
	for n in get_tree().root.find_children("SmallCrank", "Node3D", true, false):
		if nsc >= 4: break
		var piv: Node3D = null
		for ch in n.get_children(): if ch is Node3D and not (ch is VisualInstance3D): piv = ch
		if piv == null: continue
		var own2: Node = n.get_parent()
		while own2 and not (own2.get("crank") == piv or own2.get("crank_pivot") == piv): own2 = own2.get_parent()
		if own2 == null: continue
		var kick := func():
			if "spin" in own2: own2.spin = 1.0
			if "wob" in own2: own2.wob = 1.0
			own2.set_process(true); own2.set_physics_process(true)
		cases.append({ name = "smallcrank%d_%s" % [nsc, own2.name], parts = [piv], fire = kick, rot = true, block = false, dur = 3.0, cont = true }); nsc += 1
	var ns := 0
	for sw in get_tree().get_nodes_in_group("switches"):
		if ns >= 3 or not ("prop" in sw) or sw.prop == null or sw.dead: continue
		var cr2: Node3D = sw.prop._crank
		cases.append({ name = "crankswitch%d" % ns, parts = [cr2], fire = func(): sw.damage(1.0, Vector3.ZERO, Vector3.ZERO), rot = true, block = false, dur = 1.6 }); ns += 1

## the lowest metre of a slewing part's meshes, in its own frame: its centre should sit on the turning axis (x, z = 0)
func _base_check(piv: Node3D, skip: Node3D) -> void:
	var lo := INF; var vs := []
	for m in piv.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if skip and (skip == mi or skip.is_ancestor_of(mi)): continue
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var xf: Transform3D = piv.global_transform.affine_inverse() * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var arr = mi.mesh.surface_get_arrays(si)
			if arr == null or arr.is_empty(): continue
			for v in arr[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = xf * v
				vs.append(w); lo = minf(lo, w.y)
	var bb := AABB(); var first := true
	for w in vs:
		if w.y > lo + 1.0: continue
		if first: bb = AABB(w, Vector3.ZERO); first = false
		else: bb = bb.expand(w)
	var c := bb.get_center()
	print("[hinge352] CRANEBASE %s base box %s..%s centre off axis %.2f m" % [piv.get_path(), bb.position.snapped(Vector3.ONE * 0.01), bb.end.snapped(Vector3.ONE * 0.01), Vector2(c.x, c.z).length()])

# ---------------------------------------------------------------- one case
func _box(p: Node3D) -> AABB:      # part-local box of its meshes
	var a := AABB(); var first := true
	for m in p.find_children("*", "VisualInstance3D", true, false) + ([p] if p is VisualInstance3D else []):
		var v := m as VisualInstance3D
		if not v.is_visible_in_tree() or v is Light3D or v is GPUParticles3D or v is CPUParticles3D: continue
		var b: AABB = p.global_transform.affine_inverse() * v.global_transform * v.get_aabb()
		if first: a = b; first = false
		else: a = a.merge(b)
	return a

func _pts(b: AABB) -> Array:
	var ps := []
	for i in 3: for j in 3: for k in 3:
		ps.append(b.position + b.size * Vector3(i * 0.5, j * 0.5, k * 0.5))
	return ps

func _own(p: Node) -> Array:
	var r := []
	for c in p.find_children("*", "CollisionObject3D", true, false) + ([p] if p is CollisionObject3D else []): r.append((c as CollisionObject3D).get_rid())
	return r

func _hits(p: Node3D, b: AABB, own: Array) -> Dictionary:
	var sh := BoxShape3D.new(); sh.size = (b.size - Vector3.ONE * 0.04).max(Vector3.ONE * 0.01)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh
	q.transform = p.global_transform * Transform3D(Basis.IDENTITY, b.get_center())
	q.transform.basis = q.transform.basis.orthonormalized()
	q.exclude = own; q.collide_with_areas = false
	q.collision_mask = 1      # the world (not rails31's invisible Vesk-only guards on layers 10/11 over railings and bars)
	var r := {}
	for h in p.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var c: Node = h.collider
		if c: r[c.get_instance_id()] = str(c.get_path()).right(60)
	return r

func _covered(p: Node3D, b: AABB, w: Vector3) -> bool:
	var l: Vector3 = p.global_transform.affine_inverse() * w
	return b.grow(0.05).has_point(l)

func _blocked(world: World3D, w: Vector3) -> bool:
	var sh := SphereShape3D.new(); sh.radius = 0.12
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis.IDENTITY, w)
	return not world.direct_space_state.intersect_shape(q, 1).is_empty()

func _run(c: Dictionary) -> void:
	cur_name = c.name
	var parts: Array = c.parts.filter(func(p): return p != null and is_instance_valid(p))
	if parts.is_empty(): log_lines.append("%s\t0\tgone" % c.name); return
	var P: Node3D = parts[0]
	var box := _box(P)
	if box.size == Vector3.ZERO: box = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
	var world := P.get_world_3d()
	var own := []
	for p in parts: own += _own(p)
	if c.has("bar"): own += _own(c.bar)
	if c.get("also") != null and is_instance_valid(c.also): own += _own(c.also)
	var rest_x: Transform3D = P.transform if c.get("local", false) else P.global_transform
	var rest_g: Transform3D = P.global_transform
	var pts := _pts(box)
	var door_pt: Vector3 = c.door if c.has("door") else rest_g * box.get_center()
	var check_gap: bool = c.get("block", true)
	var rest_hits := _hits(P, box, own)
	# a boom bar is hinged on the end post of its railing: its hinge corner swings ~3 cm into that post as it turns. Leave
	# the first 6 cm at the pivot end (local x 0) out of the clip test.
	var cbox := AABB(box.position, box.size - Vector3(0.06, 0, 0)) if c.get("bar") != null else box
	var hist: Array = []        # [t, xform]
	var clip := {}
	var gap := 0.0; var ghost := 0.0
	sounds.clear()
	# pooled players (yard_life, Snd pools) are reused and moved, not added: watch them all for a fresh start (the
	# distance is taken where it plays)
	var near := []
	var ctr0: Vector3 = rest_g * box.get_center()
	for a in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if is_instance_valid(a): near.append([a, (a as AudioStreamPlayer3D).playing, (a as AudioStreamPlayer3D).get_playback_position()])
	t0 = gtime
	c.fire.call()
	var last_move := 0.0
	var started := -1.0
	var prev: Transform3D = rest_x
	var dt := 1.0 / Engine.physics_ticks_per_second   # (with --fixed-fps 60 a frame is 1/60 s of game time)
	var frames := int(Engine.physics_ticks_per_second * maxf(12.0, float(c.get("dur", 0.0)) + 1.0))
	var bar: Node3D = c.get("bar")
	var bar_log := []      # [t, arm angle, collider on]
	var mv_ev := []; var was_moving := true
	var bar_clip := {}
	for f in frames:
		await get_tree().physics_frame
		if f == 0: pass
		if not is_instance_valid(P): break
		var now := gtime - t0
		var x: Transform3D = P.global_transform
		if c.get("local", false): x = P.transform
		hist.append([now, x])
		var moved := x.origin.distance_to(prev.origin) > 0.0005 or not x.basis.is_equal_approx(prev.basis)
		if moved != was_moving and c.get("cont", false): mv_ev.append("%s@%.2f" % ["go" if moved else "stop", now])
		was_moving = moved
		if moved:
			last_move = now
			if started < 0.0: started = now
			var hits_now := _hits(P, cbox, own)
			for k in hits_now.keys():
				if not rest_hits.has(k):
					clip[k] = hits_now[k] if not clip.has(k) else clip[k]
					if bar:    # which stretch of the arm (0 = pivot end) and at what angle
						var n8 := 8
						for si in n8:
							var sb := AABB(Vector3(box.position.x + box.size.x * si / n8, box.position.y, box.position.z), Vector3(box.size.x / n8, box.size.y, box.size.z))
							if _hits(P, sb, own).has(k):
								var key := "%d" % k
								if not bar_clip.has(key): bar_clip[key] = []
								bar_clip[key].append("%.2f:%d" % [bar.arm.rotation.z, n8 - 1 - si])
		var cov := _covered(P, box, door_pt) and P.is_visible_in_tree()
		if c.get("cover") != null and is_instance_valid(c.cover): cov = _covered(c.cover, _box(c.cover), door_pt) and P.is_visible_in_tree()
		if c.get("cover2") != null and is_instance_valid(c.cover2): cov = cov or (_covered(c.cover2, _box(c.cover2), door_pt) and (c.cover2 as Node3D).is_visible_in_tree())
		var blk := _blocked(world, door_pt)
		if parts.size() == 2: cov = cov or (_covered(parts[1], _box(parts[1]), door_pt) and parts[1].is_visible_in_tree())
		if f > 0 and check_gap:
			if cov and not blk: gap += dt
			if blk and not cov:
				ghost += dt
				if args.has("--hinge352-why"):
					var sq := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.12; sq.shape = sp; sq.transform = Transform3D(Basis.IDENTITY, door_pt)
					var hh := world.direct_space_state.intersect_shape(sq, 2)
					print("[hinge352] WHY ghost %s t %.2f at %s: %s cover2 %s vis %s box %s local %s" % [c.name, now, door_pt, ", ".join(hh.map(func(x): return str((x.collider as Node).get_path()).right(50))), c.get("cover2"),
						c.cover2.is_visible_in_tree() if c.get("cover2") else "-", _box(c.cover2) if c.get("cover2") else "-", (c.cover2.global_transform.affine_inverse() * door_pt) if c.get("cover2") else "-"])
		prev = x
		if bar and is_instance_valid(bar): bar_log.append([now, bar.arm.rotation.z, not bar.body.disabled])
		for w in near:
			if not is_instance_valid(w[0]): continue
			var ap := w[0] as AudioStreamPlayer3D
			var pp := ap.get_playback_position()
			if ap.playing and (not w[1] or pp + 0.05 < w[2]):
				sounds.append([gtime, ap, String(ap.stream.resource_path).get_file().get_basename() if ap.stream else "?", ap.global_position])
			w[1] = ap.playing; w[2] = pp
		var dur: float = c.get("dur", 0.0)
		if dur > 0.0:
			if now >= dur: break
		else:
			if started >= 0.0 and now - last_move > 1.2: break
			if started < 0.0 and now > 6.0: break
	# remove end-state hits (resting against something when open is not a sweep through it)
	if is_instance_valid(P):
		var end_hits := _hits(P, box, own)
		for k in end_hits.keys(): clip.erase(k)
	# what each clipped collider is: its layers and where its shapes are against the part's resting box (a collider wholly
	# below the resting box's floor is the ground the part sinks into)
	var base_y: float = (rest_g * box).position.y
	for k in clip.keys():
		var cn = instance_from_id(k)
		if not (cn is CollisionObject3D): continue
		var lo := INF; var hi := -INF
		for cs in (cn as Node).find_children("*", "CollisionShape3D", false, false):
			var sh = (cs as CollisionShape3D).shape
			var ab: AABB = (cs as Node3D).global_transform * (AABB(-sh.size / 2, sh.size) if sh is BoxShape3D else (sh as Shape3D).get_debug_mesh().get_aabb())
			lo = minf(lo, ab.position.y); hi = maxf(hi, ab.end.y)
		var below := hi <= base_y + 0.05
		print("[hinge352] CLIPAT %s %s layers %d shapes y %.2f..%.2f part rest box y %.2f..%.2f%s" % [c.name, (cn as Node).get_path(), (cn as CollisionObject3D).collision_layer,
			lo, hi, base_y, (rest_g * box).end.y, "  (below the part's rest floor: the ground a sinking part sinks into, not counted)" if below else ""])
		if below and c.name.begins_with("fieldgate_"): clip.erase(k)
	var res := _motion(hist, rest_x, pts, c.rot, c.get("cont", false))
	if bar_log.size(): _bar_report(c.name, bar_log)
	for k in bar_clip.keys():
		var l: Array = bar_clip[k]
		var nd = instance_from_id(int(k))
		print("[hinge352] BARCLIP %s %s first %s last %s (%d frames; angle:segment, 0 = pivot end, 7 = tip)" % [c.name, (nd as Node).get_path() if nd else k, l[0], l[-1], l.size()])
	if mv_ev.size(): print("[hinge352] MOVES %s %s" % [c.name, " ".join(mv_ev)])
	if c.get("padsink", false) and is_instance_valid(P):     # how much of the sinking lock still stood above its floor when it was hidden
		var top_end: float = (P.global_transform * box).end.y
		var base0: float = (rest_g * box).position.y
		print("[hinge352] PADSINK %s box h %.2f sink %.2f top-above-base at hide %.2f visible %s" % [c.name, box.size.y, rest_g.origin.y - P.global_position.y, top_end - base0, P.visible])
	if c.rot and is_instance_valid(P): print("[hinge352] BOX %s local %s..%s scale %s clip %s" % [c.name, box.position.snapped(Vector3.ONE * 0.01), box.end.snapped(Vector3.ONE * 0.01), P.global_basis.get_scale().snapped(Vector3.ONE * 0.01), _clipinfo(clip)])
	# visible part vs its own colliders, at the end (local to the first part's parent)
	for p in parts:
		if not is_instance_valid(p): continue
		var pb := _box(p)
		var vis: AABB = p.global_transform * pb
		for cs in p.find_children("*", "CollisionShape3D", true, false):
			var sh = (cs as CollisionShape3D).shape
			if sh is BoxShape3D:
				var cb: AABB = (cs as Node3D).global_transform * AABB(-sh.size / 2, sh.size)
				print("[hinge352] FIT %s %s visual %s..%s collider %s..%s" % [c.name, p.name, vis.position.snapped(Vector3.ONE * 0.01), vis.end.snapped(Vector3.ONE * 0.01), cb.position.snapped(Vector3.ONE * 0.01), cb.end.snapped(Vector3.ONE * 0.01)])
	var snd := []
	var ctr: Vector3 = rest_g * box.get_center()
	for s in sounds:
		var pos: Vector3 = s[3]
		if pos != Vector3.INF and pos.distance_to(ctr) > 30.0: continue      # someone else's sound
		snd.append("%s@%+.2fs/%s" % [s[2], s[0] - t0 - maxf(started, 0.0), ("%.1fm" % pos.distance_to(ctr)) if pos != Vector3.INF else "2d"])
	var line := "%s\t%d\t%.2f\t%.2f\t%.2f\t%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%s" % [c.name, parts.size(), res.travel, maxf(last_move - maxf(started, 0.0), 0.0),
		res.pivot, ",".join(clip.values()) if clip.size() else "-", ("%.2f" % gap) if check_gap else "-", ("%.2f" % ghost) if check_gap else "-", res.snap, res.start, res.end, res.back, " ".join(snd) if snd.size() else "-"]
	log_lines.append(line)
	print("[hinge352] CASE ", line)
	await get_tree().create_timer(0.5, true, false, true).timeout

## travel per frame along the motion, ease and overshoot, and (rotations) the best-staying point of the box
func _motion(hist: Array, rest: Transform3D, pts: Array, rot: bool, cont := false) -> Dictionary:
	var r := { travel = 0.0, pivot = -1.0, snap = 0.0, start = 0.0, end = 0.0, back = 0.0 }
	if hist.size() < 2: return r
	if cont:
		# a part already moving (spinners, swinging jibs, running lifts): widest excursion, the hinge, and how even the
		# motion is: snap = biggest frame step / median frame step of its fastest point (1 = even, > 2 = a jump)
		var far2 := Vector3.ZERO; var best2 := -1.0
		for p in pts:
			var w := 0.0
			for h in hist: w = maxf(w, ((h[1] as Transform3D) * p).distance_to(rest * p))
			if w > best2: best2 = w; far2 = p
		r.travel = best2
		if _arg("--hinge352-series", "?") != "?":
			var sf := FileAccess.open(_arg("--hinge352-series") + "/" + cur_name + ".tsv", FileAccess.WRITE)
			for h in hist: sf.store_line("%.4f\t%.4f" % [h[0], ((h[1] as Transform3D) * far2).distance_to(rest * far2)])
			sf.close()
		var st := []
		for i in range(1, hist.size()): st.append(((hist[i][1] as Transform3D) * far2).distance_to((hist[i - 1][1] as Transform3D) * far2))
		var so := st.filter(func(v): return v > 1e-4); so.sort()      # moving frames only (lifts hold at their stops)
		if so.is_empty(): so = [0.0]
		var med: float = so[so.size() / 2]
		r.snap = (st.max() / med) if med > 1e-5 else 0.0
		if rot:
			var lo3 := INF
			for p in pts:
				var w := 0.0
				for h in hist: w = maxf(w, ((h[1] as Transform3D) * p).distance_to(rest * p))
				lo3 = minf(lo3, w)
			r.pivot = lo3
		return r
	var endx: Transform3D = hist[-1][1]
	# a scalar progress: the box point that moves most, distance from rest along rest->end
	var far := Vector3.ZERO; var best := -1.0
	for p in pts:
		var d: float = (endx * p).distance_to(rest * p)
		if d > best: best = d; far = p
	var total := best
	r.travel = total
	if total < 0.005:
		# spins and swings come back to rest: report the widest excursion and the hinge, no ease numbers
		for h in hist: for p in pts: r.travel = maxf(r.travel, ((h[1] as Transform3D) * p).distance_to(rest * p))
		if rot:
			var lo2 := INF
			for p in pts:
				var w := 0.0
				for h in hist: w = maxf(w, ((h[1] as Transform3D) * p).distance_to(rest * p))
				lo2 = minf(lo2, w)
			r.pivot = lo2
		return r
	var a0: Vector3 = rest * far; var dirv: Vector3 = ((endx * far) - a0)
	var s := []
	for h in hist: s.append(((h[1] as Transform3D) * far - a0).dot(dirv) / (dirv.length_squared()))
	if _arg("--hinge352-series", "?") != "?":     # progress per frame (0 = rest, 1 = end) for charts
		var sf := FileAccess.open(_arg("--hinge352-series") + "/" + cur_name + ".tsv", FileAccess.WRITE)
		for i in s.size(): sf.store_line("%.4f\t%.4f" % [hist[i][0], s[i]])
		sf.close()
	var steps := []
	for i in range(1, s.size()): steps.append(absf(s[i] - s[i - 1]))
	var peak: float = steps.max()
	var moving := []
	for i in steps.size(): if steps[i] > peak * 0.02: moving.append(i)
	if moving.size():
		r.start = steps[moving[0]] / peak; r.end = steps[moving[-1]] / peak
	r.snap = peak
	var mn: float = s.min(); var mx: float = s.max()
	r.back = maxf(-mn, mx - 1.0)
	if rot:
		var lo := INF
		for h in hist:
			pass
		for p in pts:
			var worst := 0.0
			for h in hist: worst = maxf(worst, ((h[1] as Transform3D) * p).distance_to(rest * p))
			lo = minf(lo, worst)
		r.pivot = lo
	return r

## a boom bar gate: when it starts down, lands, and when its collider comes on; time its collider stands while the bar
## is still clearly up (ghost: bar above ~35 deg) and time it is down with no collider (gap)
func _bar_report(nm: String, bl: Array) -> void:
	var ghost := 0.0; var gap := 0.0; var ev := []
	for i in range(1, bl.size()):
		var dt: float = bl[i][0] - bl[i - 1][0]
		var a: float = bl[i][1]; var on: bool = bl[i][2]
		if on and a < -0.6: ghost += dt
		if not on and a > -0.15: gap += dt
		if on != bl[i - 1][2]: ev.append("col_%s@%.2f" % ["on" if on else "off", bl[i][0]])
		var was: float = bl[i - 1][1]
		if was == 0.0 and a < 0.0: ev.append("up_start@%.2f" % bl[i - 1][0])
		if was <= -0.05 and a > was and (i < 2 or bl[i - 2][1] >= was): ev.append("down_start@%.2f(%.2f)" % [bl[i - 1][0], was])
		if was < 0.0 and a >= -0.001 and (i + 1 >= bl.size() or true): ev.append("landed@%.2f" % bl[i][0])
	print("[hinge352] BAR %s ghost %.2f s gap %.2f s  %s" % [nm, ghost, gap, " ".join(ev)])

func _clipinfo(clip: Dictionary) -> String:
	var o := []
	for k in clip.keys():
		var n = instance_from_id(k)
		if n is Node3D:
			for cs in (n as Node).find_children("*", "CollisionShape3D", false, false):
				var sh = (cs as CollisionShape3D).shape
				o.append("%s %s %s" % [(cs as Node3D).global_position.snapped(Vector3.ONE * 0.01), sh.size if sh is BoxShape3D else sh.get_class(), (n as Node).get_parent().name])
	return "; ".join(o)
