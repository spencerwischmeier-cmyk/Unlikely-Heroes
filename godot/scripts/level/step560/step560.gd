extends RefCounted
## step560: the climbing blocks hold up close. PC only; `--no-step560` = off, `--step560-log` lists what it changed.
## level_skyharbor.gd's block() makes a plain box with a glowing lip. The look passes dressed or replaced most of them; the
## ones they left (the Signal Mast's steps, the docks' landings, two scrap blocks in the yard) stood there as
## bare cubes. Just before the batcher merges the level, each one still showing gets a proper body in place: a deck plate on
## top (the same surface it had), corner posts, a skirt, and pressed, vented or hatched side panels. A thin one gets a channel edge
## with bolts. Size, place, collider, lip and node stay the same.
const Device := preload("res://scripts/device.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-step560") and Device.tier() == "pc"
const F265 := preload("res://scripts/level/flake265/flake265.gd")
const STONE := 8.0      # ground.gd's masonry side
const TALL := 0.75      # a lower one is a slab
const POST := 0.17
const PLATE := 0.075

static func run(L: Node3D, on: Node) -> void:
	if not ON or L == null: return
	var log_ := OS.get_cmdline_user_args().has("--step560-log"); var t0 := Time.get_ticks_usec()
	var found: Array = await _find(L, on)
	if found.is_empty() or not is_instance_valid(L): return
	# the shapes are worked out on a worker thread (about 25 ms each), then put in place one a frame
	var jobs: Array = found.filter(func(id): return is_instance_id_valid(id)).map(func(id):
		var b: MeshInstance3D = instance_from_id(id)
		return {id = id, size = (b.mesh as BoxMesh).size, turn = int(absf(b.global_position.x) * 7.0 + absf(b.global_position.z) * 3.0), out = null})
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: jobs[i].out = body(jobs[i].size, jobs[i].turn), jobs.size(), 1, true)
	while not WorkerThreadPool.is_group_task_completed(task):
		if not await F265.frame(on): break
	WorkerThreadPool.wait_for_group_task_completion(task)
	var worst := 0
	for j in jobs:
		if not is_instance_valid(L) or not is_instance_valid(on): return
		var b := instance_from_id(j.id) as MeshInstance3D
		if b == null or not (b.mesh is BoxMesh): continue
		var t := Time.get_ticks_usec(); var at := b.global_position
		_dress(b, j.out)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		if log_: print("[step560] ", at.snapped(Vector3.ONE * 0.1), " ", (j.size as Vector3).snapped(Vector3.ONE * 0.01), " ", b.get_path())
		if not await F265.frame(on): return
	if log_: print("[step560] %d blocks: longest search slice %.1f ms, longest swap %.1f ms, done after %.0f ms" % [jobs.size(), _slice / 1000.0, worst / 1000.0, (Time.get_ticks_usec() - t0) / 1000.0])

## the blocks that still show as plain boxes: a solid box with its lip just under the top
static var _slice := 0
static func _find(L: Node3D, on: Node) -> Array:
	var out: Array = []; var stack: Array = [L.get_instance_id()]; var t := Time.get_ticks_usec(); _slice = 0      # ids: nodes may be freed between slices
	while not stack.is_empty():
		var p = instance_from_id(stack.pop_back())
		if p == null: continue
		var boxes: Array = []; var lips: Array = []
		for c in p.get_children():
			if c.get_child_count() > 0: stack.append(c.get_instance_id())
			if not (c is MeshInstance3D and c.mesh is BoxMesh): continue
			var s: Vector3 = c.mesh.size
			if minf(s.x, s.z) < 1.3 or maxf(s.x, s.z) > 13.0: continue
			if absf(s.y - 0.05) < 0.001 and c.material_override is BaseMaterial3D and c.material_override.emission_enabled: lips.append(c)
			elif s.y >= 0.35 and s.y <= 4.0 and not c.find_children("*", "StaticBody3D", false, false).is_empty(): boxes.append(c)
		for l in lips:
			for b in boxes:
				var d: Vector3 = l.position - b.position; var s: Vector3 = b.mesh.size
				if absf(d.x) > 0.01 or absf(d.z) > 0.01 or absf(d.y - (s.y / 2.0 - 0.03)) > 0.01 or absf(l.mesh.size.x - s.x - 0.03) > 0.004 or absf(l.mesh.size.z - s.z - 0.03) > 0.004: continue
				var m: Material = b.material_override
				if not b.is_visible_in_tree() or b.layers == 0 or m == null or b.basis != Basis.IDENTITY: continue
				if m is ShaderMaterial and is_equal_approx(_num(m, "side_layer"), STONE): continue      # masonry (gardens, plaza roofs) is right as a plain block
				out.append(b.get_instance_id()); break
		var us := Time.get_ticks_usec() - t; _slice = maxi(_slice, us)
		if us > 3000:
			if not await F265.frame(on): return []
			t = Time.get_ticks_usec()
	return out

static func _num(m: ShaderMaterial, k: String) -> float:
	var v = m.get_shader_parameter(k)
	return float(v) if v != null else -1.0

static func _dress(b: MeshInstance3D, k) -> void:
	var top: Material = b.material_override
	var panel: Material = top      # the yard's scrap blocks keep their own rust all over
	if top is ShaderMaterial:      # as dark or as pale as the block's sides were
		panel = M.worn("paint", Color(0.5, 0.47, 0.44) if is_equal_approx(_num(top, "side_layer"), 6.0) else Color(0.8, 0.79, 0.8), 0.3, 0.35, 0.6, 0.0)
	var mats := {top = top, panel = panel, frame = M.worn("paint", Color(0.27, 0.29, 0.33), 0.3, 0.5, 0.5, 0.0), dark = _dark(), bolt = _bolts()}
	var am := ArrayMesh.new()
	for m in k.p:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = k.p[m]; a[Mesh.ARRAY_NORMAL] = k.n[m]; a[Mesh.ARRAY_INDEX] = k.ix[m]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); am.surface_set_material(am.get_surface_count() - 1, mats[m])
	b.mesh = am; b.material_override = null

static var _mats := {}
static func _dark() -> Material:
	if not _mats.has("dark"): _mats.dark = M.std(Color(0.05, 0.055, 0.065), 0.2, 0.8)
	return _mats.dark
static func _bolts() -> Material:
	if not _mats.has("bolt"): _mats.bolt = M.metal(Color(0.42, 0.44, 0.48))
	return _mats.bolt

static func body(s: Vector3, turn: int):
	var k := P532.Kit532.new(); var h := s / 2.0
	k.box("top", Vector3(0, h.y - PLATE / 2.0, 0), Vector3(s.x, PLATE, s.z), 0.018)
	if s.y < TALL: _slab(k, s)
	else:
		k.box("frame", Vector3(0, -PLATE / 2.0, 0), Vector3(s.x - 0.28, s.y - PLATE, s.z - 0.28), 0.01)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				k.box("frame", Vector3(x * (h.x - POST / 2.0 - 0.012), -PLATE / 2.0, z * (h.z - POST / 2.0 - 0.012)), Vector3(POST, s.y - PLATE, POST), 0.022)
				k.box("frame", Vector3(x * (h.x - 0.15), -h.y + 0.02, z * (h.z - 0.15)), Vector3(0.29, 0.04, 0.29), 0.01)      # its foot
		for f in 4:
			var yaw := f * PI / 2.0
			var w := (s.x if f % 2 == 0 else s.z); var out := (h.z if f % 2 == 0 else h.x)
			_side(k, Transform3D(Basis(Vector3.UP, yaw), Basis(Vector3.UP, yaw) * Vector3(0, 0, out)), w, s.y, (f + turn) % 4)
	return k

## one side, drawn facing +z with its outer face at z 0
static func _side(k, xf: Transform3D, w: float, H: float, kind: int) -> void:
	var y0 := -H / 2.0; var y1 := H / 2.0 - PLATE; var iw := w - POST * 2.0 - 0.02
	var c := P532.Kit532.new()
	c.box("frame", Vector3(0, y1 - 0.06, -0.075), Vector3(iw + 0.06, 0.12, 0.11), 0.014)
	c.box("frame", Vector3(0, y0 + 0.1, -0.075), Vector3(iw + 0.06, 0.2, 0.11), 0.014)
	var lo := y0 + 0.2; var hi := y1 - 0.12
	var rows := 2 if hi - lo > 1.9 else 1
	var cols := maxi(1, roundi(iw / 1.7))
	var rh := (hi - lo - (rows - 1) * 0.1) / rows; var cw := (iw - (cols - 1) * 0.1) / cols
	for r in range(1, rows): c.box("frame", Vector3(0, lo + r * (rh + 0.1) - 0.05, -0.08), Vector3(iw + 0.06, 0.1, 0.1), 0.014)
	for q in range(1, cols): c.box("frame", Vector3(-iw / 2.0 + q * (cw + 0.1) - 0.05, (lo + hi) / 2.0, -0.08), Vector3(0.1, hi - lo + 0.04, 0.1), 0.014)
	for r in rows:
		for q in cols:
			var at := Vector3(-iw / 2.0 + cw / 2.0 + q * (cw + 0.1), lo + rh / 2.0 + r * (rh + 0.1), 0.0)
			_panel(c, at, cw, rh, kind if r == rows - 1 and q == (kind % cols) else 0)
	for x in [-1.0, 1.0]:      # bolts down the posts
		for y in [y0 + 0.13, y1 - 0.1, (y0 + y1) / 2.0]: _bolt(c, Vector3(x * (w / 2.0 - POST / 2.0 - 0.012), y, -0.013))
	k.add(c, xf)

static func _panel(c, at: Vector3, w: float, h: float, kind: int) -> void:
	c.box("panel", at + Vector3(0, 0, -0.105), Vector3(w + 0.03, h + 0.03, 0.05), 0.006)
	match kind:
		1:      # a louvred vent
			var vw := minf(w * 0.7, 1.1); var vh := minf(h * 0.5, 0.55); var v := at + Vector3(0, h * 0.12, 0)
			c.box("dark", v + Vector3(0, 0, -0.085), Vector3(vw, vh, 0.03), 0.004)
			var n := maxi(3, int(vh / 0.075))
			for i in n: c.boxt("panel", Transform3D(Basis(Vector3.RIGHT, 0.75), v + Vector3(0, vh * ((i + 0.5) / n - 0.5), -0.058)), Vector3(vw - 0.03, 0.06, 0.009), 0.003)
			for x in [-1.0, 1.0]: c.box("frame", v + Vector3(x * vw / 2.0, 0, -0.062), Vector3(0.045, vh + 0.07, 0.05), 0.01)
			for y in [-1.0, 1.0]: c.box("frame", v + Vector3(0, y * (vh / 2.0 + 0.012), -0.062), Vector3(vw + 0.04, 0.045, 0.05), 0.01)
		2:      # a hatch: hinges on one side, a pull on the other
			var dw := minf(w * 0.72, 0.95); var dh := h * 0.84
			c.box("panel", at + Vector3(0, 0, -0.068), Vector3(dw, dh, 0.034), 0.014)
			for y in [-0.33, 0.33]:
				c.box("frame", at + Vector3(-dw / 2.0 + 0.04, y * dh, -0.05), Vector3(0.12, 0.05, 0.012), 0.004)
				c.turn("bolt", [[0.0, -0.045], [0.014, -0.045], [0.014, 0.045], [0.0, 0.045]], Transform3D(Basis.IDENTITY, at + Vector3(-dw / 2.0 - 0.012, y * dh, -0.052)), 12)
			var hx := at + Vector3(dw / 2.0 - 0.1, 0, 0)
			c.tube("bolt", [hx + Vector3(0, -0.1, -0.055), hx + Vector3(0, -0.085, -0.024), hx + Vector3(0, 0.0, -0.016), hx + Vector3(0, 0.085, -0.024), hx + Vector3(0, 0.1, -0.055)], 0.011, 10)
		_:      # pressed ribs
			var n := maxi(2, roundi(w / 0.42))
			for i in n: c.box("panel", at + Vector3(w * ((i + 0.5) / n - 0.5), 0, -0.082), Vector3(0.11, h * 0.86, 0.045), 0.02)

## a thin landing: a channel round its edge, bolted at the corners and along the sides
static func _slab(k, s: Vector3) -> void:
	var h := s / 2.0
	k.box("frame", Vector3(0, -PLATE / 2.0, 0), Vector3(s.x - 0.18, s.y - PLATE, s.z - 0.18), 0.01)
	for f in 4:
		var bs := Basis(Vector3.UP, f * PI / 2.0); var w := (s.x if f % 2 == 0 else s.z); var out := (h.z if f % 2 == 0 else h.x)
		var c := P532.Kit532.new(); var fl := 0.05
		c.box("frame", Vector3(0, h.y - PLATE - fl / 2.0, -0.055), Vector3(w - 0.02, fl, 0.09), 0.012)
		c.box("frame", Vector3(0, -h.y + fl / 2.0, -0.055), Vector3(w - 0.02, fl, 0.09), 0.012)
		c.box("panel", Vector3(0, -PLATE / 2.0, -0.085), Vector3(w - 0.12, s.y - PLATE - 0.04, 0.03), 0.004)
		var n := maxi(1, roundi(w / 1.1))
		for i in n + 1:      # stiffeners
			var x := lerpf(-w / 2.0 + 0.055, w / 2.0 - 0.055, float(i) / n)
			c.box("frame", Vector3(x, -PLATE / 2.0, -0.048), Vector3(0.05, s.y - PLATE - 0.02, 0.07), 0.01)
			if i < n: _bolt(c, Vector3(x + w / n / 2.0, -PLATE / 2.0, -0.07))
		k.add(c, Transform3D(bs, bs * Vector3(0, 0, out)))

static func _bolt(c, at: Vector3) -> void:
	c.turn("bolt", [[0.03, 0.0], [0.03, 0.006], [0.021, 0.008], [0.02, 0.018], [0.015, 0.022], [0.0, 0.023]], Transform3D(Basis(Vector3.RIGHT, PI / 2), at), 12)

# ------------------------------------------------------------------ the yard's lift trucks (life70)
static var _lift: ArrayMesh
## a small lift truck in the same places, sizes and colours as life70's stack of boxes: a rounded body with a counterweight,
## a seat, a wheel to steer by, a tube cage, tyres on hubs, a channel mast with a carriage and tapered forks. Front is +z.
static func forklift() -> MeshInstance3D:
	if _lift == null:
		var k := P532.Kit532.new()
		k.box("body", Vector3(0, 0.44, 0.1), Vector3(0.92, 0.28, 1.12), 0.05)                 # floor and front
		k.box("body", Vector3(0, 0.56, -0.58), Vector3(1.0, 0.5, 0.56), 0.1)                  # counterweight
		k.box("body", Vector3(0, 0.66, 0.5), Vector3(0.86, 0.3, 0.26), 0.06)                  # dash
		for y in [0.5, 0.58, 0.66]: k.box("dark", Vector3(0, y, -0.862), Vector3(0.56, 0.028, 0.02), 0.006)      # vents
		k.box("dark", Vector3(0, 0.86, -0.5), Vector3(0.6, 0.12, 0.46), 0.045)                # seat
		k.boxt("dark", Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 1.1, -0.72)), Vector3(0.56, 0.44, 0.1), 0.04)
		k.tube("dark", [Vector3(0, 0.78, 0.46), Vector3(0, 0.95, 0.34), Vector3(0, 1.06, 0.24)], 0.022, 10)
		var wh := []; var tilt := Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 1.07, 0.23))
		for i in 25: wh.append(tilt * Vector3(cos(TAU * i / 24.0) * 0.17, 0, sin(TAU * i / 24.0) * 0.17))
		k.tube("dark", wh, 0.016, 8)
		k.boxt("dark", tilt, Vector3(0.32, 0.018, 0.035), 0.006)
		for x in [-0.42, 0.42]:      # cage: one bent tube a side
			k.tube("dark", [Vector3(x, 0.6, -0.72), Vector3(x, 1.2, -0.72), Vector3(x, 1.78, -0.71), Vector3(x, 1.88, -0.64), Vector3(x, 1.89, -0.35), Vector3(x, 1.88, -0.08), Vector3(x, 1.78, 0.0), Vector3(x, 1.3, 0.06), Vector3(x, 0.6, 0.16)], 0.036, 10)
		k.box("body", Vector3(0, 1.93, -0.35), Vector3(1.0, 0.06, 0.84), 0.028)
		for i in 4: k.box("body", Vector3(0, 1.965, -0.62 + i * 0.18), Vector3(0.8, 0.025, 0.07), 0.01)
		for x in [-0.3, 0.3]:      # mast: channels, a carriage and forks
			k.box("steel", Vector3(x, 0.85, 0.82), Vector3(0.03, 1.5, 0.1), 0.008)
			for z in [0.777, 0.863]: k.box("steel", Vector3(x - signf(x) * 0.035, 0.85, z), Vector3(0.09, 1.5, 0.016), 0.005)
			k.box("dark", Vector3(x, 0.4, 0.89), Vector3(0.1, 0.46, 0.04), 0.012)
			_fork(k, x)
		for y in [0.16, 1.0, 1.57]: k.box("steel", Vector3(0, y, 0.82), Vector3(0.6, 0.06, 0.05), 0.012)
		for y in [0.28, 0.56]: k.box("dark", Vector3(0, y, 0.885), Vector3(0.78, 0.06, 0.03), 0.01)
		k.turn("steel", [[0.0, 0.16], [0.028, 0.16], [0.028, 0.9], [0.018, 0.905], [0.018, 1.5], [0.0, 1.5]], Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.82)), 14)
		for w in [[-0.5, 0.28, 0.2], [0.5, 0.24, 0.2]]:
			for x in [-1.0, 1.0]:
				var R: float = w[1]; var h: float = w[2] / 2.0
				var xf := Transform3D(Basis(Vector3.BACK, -PI / 2 * x), Vector3(x * 0.55, R, w[0]))
				k.turn("dark", [[R * 0.6, -h], [R * 0.88, -h], [R * 0.97, -h * 0.8], [R, -h * 0.5], [R, h * 0.5], [R * 0.97, h * 0.8], [R * 0.88, h], [R * 0.6, h], [R * 0.58, h * 0.75]], xf, 28)
				k.turn("steel", [[R * 0.6, h * 0.8], [R * 0.52, h * 0.72], [R * 0.46, h * 0.45], [R * 0.24, h * 0.5], [R * 0.2, h * 0.85], [0.0, h * 0.9]], xf, 24)
		var mats := {body = M.paint(Color(0.95, 0.62, 0.16)), dark = M.std(Color(0.2, 0.19, 0.22), 0.1, 0.65), steel = M.metal(Color(0.6, 0.62, 0.68))}
		_lift = ArrayMesh.new(); var ms := k.meshes()
		for m in ms:
			_lift.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (ms[m] as ArrayMesh).surface_get_arrays(0)); _lift.surface_set_material(_lift.get_surface_count() - 1, mats[m])
	var mi := MeshInstance3D.new(); mi.mesh = _lift
	return mi

## one fork: an upright heel and a blade that thins to its tip
static func _fork(k, x: float) -> void:
	k.box("dark", Vector3(x, 0.36, 0.915), Vector3(0.1, 0.38, 0.035), 0.008)
	var top := PackedVector3Array(); var n := PackedVector3Array(); var bot := PackedVector3Array(); var nb := PackedVector3Array()
	var st := [[0.9, 0.05, 0.05], [1.4, 0.05, 0.036], [1.68, 0.045, 0.016], [1.75, 0.03, 0.01]]
	for e in st:
		for sx in [-1.0, 1.0]:
			top.append(Vector3(x + sx * e[1], 0.23, e[0])); n.append(Vector3.UP)
			bot.append(Vector3(x + sx * e[1], 0.23 - e[2], e[0])); nb.append(Vector3.DOWN)
	k._grid("dark", top, n, 2); k._grid("dark", bot, nb, 2)
	for side in 2:
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for i in st.size(): vs.append(top[i * 2 + side]); vs.append(bot[i * 2 + side]); ns.append(Vector3(side * 2 - 1, 0, 0)); ns.append(Vector3(side * 2 - 1, 0, 0))
		k._grid("dark", vs, ns, 2)
	k._grid("dark", PackedVector3Array([top[6], top[7], bot[6], bot[7]]), PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]), 2)

## the crate it carries: planks in a frame, the size of the plain box it replaces
static func crate(size: Vector3) -> ArrayMesh:
	var k := P532.Kit532.new(); var h := size / 2.0
	for f in 4:
		var bs := Basis(Vector3.UP, f * PI / 2.0); var c := P532.Kit532.new(); var w := size.x
		for i in 5: c.box("w", Vector3(0, lerpf(-h.y + 0.09, h.y - 0.09, i / 4.0), -0.035), Vector3(w - 0.06, (size.y - 0.04) / 5.0 - 0.012, 0.03), 0.006)
		for x in [-1.0, 1.0]: c.box("batten", Vector3(x * (w / 2.0 - 0.055), 0, -0.012), Vector3(0.09, size.y, 0.024), 0.006)
		for y in [-1.0, 1.0]: c.box("batten", Vector3(0, y * (h.y - 0.05), -0.012), Vector3(w - 0.2, 0.09, 0.024), 0.006)
		c.boxt("batten", Transform3D(Basis(Vector3.BACK, atan2(size.y - 0.2, w - 0.2)), Vector3(0, 0, -0.014)), Vector3(Vector2(w - 0.22, size.y - 0.2).length() - 0.04, 0.08, 0.02), 0.005)
		for m in c.n: for i in c.n[m].size():      # joints a few mm wide are thinner than a shadow texel: lit from above they shine through the shade
			if c.n[m][i].y > 0.05: c.n[m][i] = Vector3.BACK
		k.add(c, Transform3D(bs, bs * Vector3(0, 0, h.z)))
	for i in 6: k.box("w", Vector3(lerpf(-h.x + 0.08, h.x - 0.08, i / 5.0), h.y - 0.02, 0), Vector3((size.x - 0.02) / 6.0 - 0.012, 0.03, size.z - 0.03), 0.006)
	k.box("joint", Vector3.ZERO, size - Vector3.ONE * 0.054, 0.004)      # shallow joints: deep ones let the sun leak in as bright slits
	k.box("w", Vector3(0, -h.y + 0.02, 0), Vector3(size.x - 0.04, 0.03, size.z - 0.04), 0.006)
	var ms := k.meshes(); var out := ArrayMesh.new()
	var col := {w = Color(0.85, 0.62, 0.2), batten = Color(0.93, 0.7, 0.27), joint = Color(0.34, 0.22, 0.09)}
	for m in ms:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (ms[m] as ArrayMesh).surface_get_arrays(0)); out.surface_set_material(out.get_surface_count() - 1, M.std(col[m], 0.0, 0.85))
	return out
