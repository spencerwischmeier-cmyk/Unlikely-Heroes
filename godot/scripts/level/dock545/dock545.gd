extends RefCounted
## dock545: Depot 7's machinery holds up close. PC only; `--no-dock545` = off.
## docks/depot.gd builds its conveyors, roll-up doors, pallet racks, fuel lines, crane towers and cargo drones from plain
## boxes and few-sided cylinders. This gives those same nodes finished shapes: channel sides, end drums and rollers and a
## ribbed belt; interlocking slats; braced racks; flanged pipes on saddles; framed towers with a ladder; bladed rotors.
## Same places, sizes, colours, motion and colliders. A mesh is swapped in place, so doors, belts, loads and rotors still
## move the nodes they always did; each piece keeps its own mesh, so the camera's see-through rule works as before.
const Device := preload("res://scripts/device.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-dock545") and Device.tier() == "pc"
static var _cache := {}

## a mesh made once: fill(builder) draws into the single material "a"
static func _once(key: String, fill: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("d545 " + key, func() -> Mesh: var s := P532.Kit532.new(); fill.call(s); return s.meshes().a)   # load614: kept on disk
		preload("res://scripts/level/o834/o834.gd").far(_cache[key])
	return _cache[key]

static func _add(to: Node3D, m: Mesh, mat: Material, at := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = "D545"; mi.mesh = m; mi.material_override = mat; mi.position = at
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi); return mi

## a hex bolt head standing on +y at `at`, turned to face `out`
static func _bolt(s, m: String, at: Vector3, out: Vector3, r := 0.022) -> void:
	var bs := Basis(Quaternion(Vector3.UP, out)) if out.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)
	s.turn(m, [[r, 0.0], [r, r * 0.6], [r * 0.8, r * 0.8], [0.0, r * 0.8]], Transform3D(bs, at), 6)

# ------------------------------------------------------------------ conveyor
## rails, stripes, caps: the builder's own nodes ([-z side, +z side]); top the moving belt, body the box under it
static func belt(frame: Node3D, len: float, width: float, side_h: float, top: MeshInstance3D, body: MeshInstance3D, rails: Array, stripes: Array, caps: Array, dark: Material) -> void:
	if not ON: return
	# the belt: ribbed rubber with raised cleats every half metre, wrapped round a drum at each end
	var mat: StandardMaterial3D = top.material_override; _rubber(mat)
	var R := 0.18
	(top.mesh as PlaneMesh).size.x = len - R * 2.0
	mat.uv1_scale = Vector3((len - R * 2.0) / 2.0, 1, 1)
	(body.mesh as BoxMesh).size.x = len - R * 2.0
	var drum := _once("drum%.2f" % width, func(s):
		var w := width - 0.32
		s.turn("a", [[0.0, -w / 2], [R - 0.02, -w / 2], [R, -w / 2 + 0.02], [R + 0.004, 0.0], [R, w / 2 - 0.02], [R - 0.02, w / 2], [0.0, w / 2]], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), 28))
	for e in [-1, 1]: _add(frame, drum, M.rubber(Color(0.17, 0.17, 0.19)), Vector3(e * (len / 2 - R), 0.01 - R, 0))
	# seen from below: cross members and idler rollers
	var s := P532.Kit532.new(); var n := int(len / 1.2)
	for i in n:
		var x := -len / 2 + 0.6 + i * 1.2
		if absf(x) > len / 2 - 0.5: continue
		s.turn("a", [[0.0, -width / 2 + 0.2], [0.07, -width / 2 + 0.2], [0.07, width / 2 - 0.2], [0.0, width / 2 - 0.2]], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, -0.4, 0)), 14)
		if x + 0.6 < len / 2 - 0.4: s.box("a", Vector3(x + 0.6, -0.4, 0), Vector3(0.1, 0.07, width - 0.3), 0.012)
	_add(frame, s.meshes().a, dark)
	# the sides: a channel with lips top and bottom, joint plates and bolts
	for k in 2:
		var out: float = -1.0 if k == 0 else 1.0
		var h := 0.5 + side_h; var c := P532.Kit532.new()
		c.box("a", Vector3(0, 0, -out * 0.02), Vector3(len, h - 0.02, 0.1), 0.02)
		for e in [-1, 1]: c.box("a", Vector3(0, e * (h / 2 - 0.035), 0), Vector3(len, 0.07, 0.15), 0.02)
		var j := -len / 2 + 0.15; var step := (len - 0.3) / maxi(1, roundi((len - 0.3) / 2.4))
		while j < len / 2:
			c.box("a", Vector3(j, 0, out * 0.035), Vector3(0.2, h - 0.15, 0.05), 0.012)
			for q in [Vector2(-0.055, -1), Vector2(0.055, -1), Vector2(-0.055, 1), Vector2(0.055, 1)]:
				_bolt(c, "a", Vector3(j + q.x, q.y * (h / 2 - 0.13), out * 0.058), Vector3(0, 0, out), 0.016)
			j += step
		(rails[k] as MeshInstance3D).mesh = c.meshes().a
		var g := P532.Kit532.new(); g.box("a", Vector3.ZERO, Vector3(len - 0.04, 0.05, 0.158), 0.022)
		(stripes[k] as MeshInstance3D).mesh = g.meshes().a
	# bearing caps: a flanged housing with a shaft end and four bolts, facing out
	var cap := _once("bearing", func(b):
		b.turn("a", [[0.12, -0.025], [0.12, 0.004], [0.112, 0.012], [0.072, 0.014], [0.066, 0.034], [0.056, 0.042], [0.03, 0.042], [0.028, 0.05], [0.0, 0.052]], Transform3D.IDENTITY, 24)
		for i in 4: _bolt(b, "a", Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4)) * 0.092 + Vector3(0, 0.013, 0), Vector3.UP, 0.013))
	for c in caps:
		c.mesh = cap
		if c.position.z < 0.0: c.rotation.x = -PI / 2

static func _rubber(mat: StandardMaterial3D) -> void:
	if not _cache.has("rubber"):
		var O735 := preload("res://scripts/level/o735/o735.gd")     # o735: as files, compressed (PC)
		var pa := O735.pic("rubber_a"); var pn := O735.pic("rubber_n")
		if pa and pn: _cache.rubber = [pa, pn]
	if not _cache.has("rubber"):
		var W := 512; var H := 256
		var im := Image.create(W, H, false, Image.FORMAT_RGB8); var hm := Image.create(W, H, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new(); rng.seed = 545
		for y in H:
			for x in W:
				var u := x % 128      # a cleat each half metre, fine ribs between
				var cleat := smoothstep(0.0, 4.0, u) * (1.0 - smoothstep(20.0, 24.0, u))
				var rib := 0.5 + 0.5 * cos(TAU * x / 8.0)
				var edge := smoothstep(0.0, 10.0, minf(y, H - 1 - y))
				var v := lerpf(0.2, 0.13, cleat) * (0.9 + 0.12 * rib * (1.0 - cleat)) * lerpf(0.8, 1.0, edge) + rng.randf_range(-0.012, 0.012)
				im.set_pixel(x, y, Color(v, v, v * 1.1)); var z := maxf(cleat, 0.22 * rib * edge) ; hm.set_pixel(x, y, Color(z, z, z))
		hm.bump_map_to_normal_map(3.0)
		im.generate_mipmaps(); hm.generate_mipmaps(true)
		_cache.rubber = [ImageTexture.create_from_image(im), ImageTexture.create_from_image(hm)]
	mat.albedo_texture = _cache.rubber[0]; mat.normal_enabled = true; mat.normal_texture = _cache.rubber[1]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

# ------------------------------------------------------------------ roll-up door
static func shutter(n: Node3D, slab: MeshInstance3D, ribs: Array, kick: MeshInstance3D, width: float, height: float, along_x: bool, dark: Material) -> void:
	if not ON: return
	var turn := Transform3D.IDENTITY if along_x else Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
	slab.mesh = _once("slats%.1f_%.1f_%s" % [width, height, along_x], func(s):
		var p := 0.125; var rows := roundi(height / p)
		for side in [1.0, -1.0]:
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for i in rows:
				# one slat: a bowed face between two tucked-in hooks
				for q in [[0.0, 0.07, -0.9], [0.1, 0.1, -0.6], [0.32, 0.122, -0.2], [0.5, 0.125, 0.0], [0.72, 0.12, 0.25], [0.93, 0.098, 0.65], [1.0, 0.07, 0.9]]:
					var y: float = -height / 2 + (i + float(q[0])) * p
					var nn := Vector3(0, q[2], side).normalized()
					for x in [-width / 2, width / 2]:
						vs.append(turn * Vector3(x, y, float(q[1]) * side)); ns.append(turn.basis * nn)
			s._grid("a", vs, ns, 2))
	var rib := _once("rib%.1f_%s" % [width, along_x], func(s): s.boxt("a", turn, Vector3(width, 0.06, 0.32), 0.022))
	for r in ribs: r.mesh = rib
	kick.mesh = _once("kick%.1f_%s" % [width, along_x], func(s):
		s.boxt("a", turn, Vector3(width, 0.6, 0.3), 0.03))
	_add(n, _once("foot%.1f_%s" % [width, along_x], func(s):
		s.boxt("a", turn * Transform3D(Basis.IDENTITY, Vector3(0, 0.025, 0)), Vector3(width, 0.05, 0.33), 0.02)      # a rubber foot
		for side in [-1.0, 1.0]:      # a lifting handle each side
			s.tube("a", [turn * Vector3(-0.2, 0.42, side * 0.14), turn * Vector3(-0.17, 0.42, side * 0.2), turn * Vector3(0.17, 0.42, side * 0.2), turn * Vector3(0.2, 0.42, side * 0.14)], 0.016, 10)), dark)

# ------------------------------------------------------------------ pallet rack
## true = built (the builder skips its boxes)
static func rack(L: Node3D, p: Vector3, steel: Material, shelf: Material) -> bool:
	if not ON: return false
	L.mesh_at(_once("rack_up", func(s):
		for sx in [-2.7, 2.7]:
			for sz in [-0.8, 0.8]:
				# an open channel with a slotted face, on a bolted foot
				s.box("a", Vector3(sx, 2.0, sz + signf(sz) * 0.066), Vector3(0.15, 4.0, 0.018), 0.005)
				for e in [-1, 1]: s.box("a", Vector3(sx + e * 0.066, 2.0, sz), Vector3(0.018, 4.0, 0.15), 0.005)
				s.box("a", Vector3(sx, 0.012, sz), Vector3(0.26, 0.024, 0.24), 0.006)
				for e in [-1, 1]: _bolt(s, "a", Vector3(sx + e * 0.1, 0.022, sz + signf(sz) * 0.09), Vector3.UP, 0.016)
			var y := 0.35      # a zigzag of flat bars between front and back
			while y < 3.6:
				for d in [1.0, -1.0]:
					var a := Vector3(sx, y, -0.76 * d); var b := Vector3(sx, y + 0.8, 0.76 * d)
					var bs := Basis(Vector3.RIGHT, atan2(b.y - a.y, b.z - a.z) * -1.0)
					if y + 0.8 <= 3.95: s.boxt("a", Transform3D(bs, (a + b) / 2), Vector3(0.03, 0.05, a.distance_to(b)), 0.008)
					y += 0.8), steel, p)
	L.mesh_at(_once("rack_shelves", func(s):
		for y in [0.15, 1.5, 2.9]:
			for sz in [-0.86, 0.86]:
				s.box("a", Vector3(0, y, sz), Vector3(5.25, 0.12, 0.08), 0.014)
				for sx in [-2.7, 2.7]:      # the hooked end plates
					s.box("a", Vector3(sx, y, sz + signf(sz) * 0.012), Vector3(0.17, 0.24, 0.05), 0.01)
					for e in [-1, 1]: _bolt(s, "a", Vector3(sx, y + e * 0.075, sz + signf(sz) * 0.036), Vector3(0, 0, signf(sz)), 0.016)
			for i in 14: s.box("a", Vector3(-2.418 + i * 0.372, y + 0.035, 0), Vector3(0.345, 0.05, 1.66), 0.012)), shelf, p)
	return true

# ------------------------------------------------------------------ fuel line
static func pipe(mi: MeshInstance3D, len: float) -> void:
	if ON: mi.mesh = _once("pipe%.2f" % len, func(s): s.turn("a", [[0.0, -len / 2 - 0.02], [0.13, -len / 2 - 0.02], [0.16, -len / 2 + 0.01], [0.16, len / 2 - 0.01], [0.13, len / 2 + 0.02], [0.0, len / 2 + 0.02]], Transform3D.IDENTITY, 24))

static func flange(ring: MeshInstance3D, saddle: MeshInstance3D) -> void:
	if not ON: return
	ring.mesh = _once("flange", func(s):
		s.turn("a", [[0.158, -0.09], [0.178, -0.085], [0.178, -0.05], [0.215, -0.046], [0.22, -0.04], [0.22, -0.007], [0.205, -0.004], [0.205, 0.004], [0.22, 0.007], [0.22, 0.04], [0.215, 0.046], [0.178, 0.05], [0.178, 0.085], [0.158, 0.09]], Transform3D.IDENTITY, 28)
		for i in 8:
			var a := TAU * (i + 0.5) / 8
			for e in [-1, 1]: _bolt(s, "a", Vector3(cos(a) * 0.199, e * 0.045, sin(a) * 0.199), Vector3(0, e, 0), 0.014))
	saddle.mesh = _once("saddle", func(s):
		s.box("a", Vector3(0, -0.185, 0), Vector3(0.3, 0.03, 0.3), 0.008)
		s.prism("a", 4, 0.13, [[1.25, -0.172], [1.0, -0.14], [0.8, 0.05], [1.0, 0.1], [1.6, 0.135], [1.62, 0.15], [1.62, 0.19], [1.5, 0.2], [0.0, 0.2]], Vector3.ZERO, PI / 4, 0.12)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: _bolt(s, "a", Vector3(c.x * 0.118, -0.172, c.y * 0.118), Vector3.UP, 0.015))

# ------------------------------------------------------------------ crane tower, hook cables
## (the striped trim under the crane stays a plain box: a later pass paints it orange only while it is one)
static func tower(plinth: MeshInstance3D, posts: Array, h: float, brass: Material) -> void:
	if not ON: return
	plinth.mesh = _once("tower%.1f" % h, func(s):
		s.box("a", Vector3(0, -0.02, 0), Vector3(2.94, h - 0.04, 2.94), 0.03)
		var bays := maxi(1, roundi(h / 2.2)); var bh := h / bays
		for f in 4:
			var t := Transform3D(Basis(Vector3.UP, f * PI / 2), Vector3.ZERO)
			for i in bays + 1:
				s.boxt("a", t * Transform3D(Basis.IDENTITY, Vector3(0, clampf(-h / 2 + i * bh, -h / 2 + 0.11, h / 2 - 0.15), 1.53)), Vector3(3.0, 0.22, 0.14), 0.02)
			for i in bays:
				var y := -h / 2 + (i + 0.5) * bh; var an := atan2(bh - 0.3, 2.7); var ln := Vector2(2.7, bh - 0.3).length()
				for e in [-1, 1]: s.boxt("a", t * Transform3D(Basis(Vector3.BACK, an * e), Vector3(0, y, 1.5 + 0.02 * e)), Vector3(ln, 0.13, 0.05), 0.012)
				s.boxt("a", t * Transform3D(Basis.IDENTITY, Vector3(0, y, 1.545)), Vector3(0.36, 0.36, 0.05), 0.012)      # the gusset where they cross
				for q in [Vector2(-0.12, 0), Vector2(0.12, 0), Vector2(0, 0.12), Vector2(0, -0.12)]:
					_bolt(s, "a", t * Vector3(q.x, y + q.y, 1.57), t.basis * Vector3(0, 0, 1), 0.024))
	var post := _once("post%.1f" % h, func(s):
		s.turn("a", [[0.2, -h / 2], [0.2, -h / 2 + 0.06], [0.176, -h / 2 + 0.08], [0.142, h / 2 - 0.35], [0.142, h / 2]], Transform3D.IDENTITY, 20)
		var y := -h / 2 + 1.1
		while y < h / 2 - 0.5:
			s.turn("a", [[0.15, y - 0.06], [0.19, y - 0.05], [0.19, y + 0.05], [0.15, y + 0.06]], Transform3D.IDENTITY, 20); y += 1.5)
	for p in posts: p.mesh = post
	# rungs up one face, bolted across the frame
	plinth.add_child(_ladder(h, brass))

static func _ladder(h: float, brass: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = "D545"; mi.material_override = brass; mi.position = Vector3(0.95, 0, 0)
	mi.mesh = _once("ladder%.1f" % h, func(s):
		for e in [-1, 1]: s.tube("a", [Vector3(e * 0.2, -h / 2 + 0.05, 1.68), Vector3(e * 0.2, 0, 1.68), Vector3(e * 0.2, h / 2 - 0.35, 1.68)], 0.02, 10)
		var y := -h / 2 + 0.25
		while y < h / 2 - 0.4:
			s.tube("a", [Vector3(-0.2, y, 1.68), Vector3(0, y, 1.68), Vector3(0.2, y, 1.68)], 0.014, 8); y += 0.3)
	return mi

## the two sling cables under the hook: a laid rope with an eye at each end
static func sling(c: MeshInstance3D) -> void:
	if ON: c.mesh = _once("sling", func(s):
		s.turn("a", [[0.04, -0.8], [0.04, 0.8]], Transform3D.IDENTITY, 14)
		for e in [-1, 1]: s.turn("a", [[0.04, e * 0.62 - 0.1], [0.062, e * 0.62 - 0.08], [0.062, e * 0.62 + 0.08], [0.04, e * 0.62 + 0.1]], Transform3D.IDENTITY, 14))

# ------------------------------------------------------------------ cargo drone
static func drone(n: Node3D, body: MeshInstance3D, lid: MeshInstance3D, arms: Array, bars: Array, dark: Material) -> void:
	if not ON: return
	body.mesh = _once("dr_body", func(s):
		s.box("a", Vector3.ZERO, Vector3(1.1, 0.34, 1.1), 0.12, 4); s.box("a", Vector3(0, -0.13, 0), Vector3(0.8, 0.14, 0.8), 0.04)
		for e in [-1, 1]: s.box("a", Vector3(e * 0.28, 0.165, 0), Vector3(0.05, 0.05, 0.9), 0.02))
	lid.mesh = _once("dr_lid", func(s):
		s.box("a", Vector3(0, -0.02, 0), Vector3(0.5, 0.16, 0.6), 0.05, 3)
		for i in 5: s.box("a", Vector3(0, 0.065, -0.2 + i * 0.1), Vector3(0.36, 0.03, 0.04), 0.01))      # cooling fins
	for a in arms: a.mesh = _once("dr_arm", func(s): s.turn("a", [[0.0, -0.45], [0.06, -0.45], [0.045, 0.3], [0.045, 0.45], [0.0, 0.45]], Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO), 14))
	for b in bars:
		b.mesh = _once("dr_rotor", func(s):
			s.turn("a", [[0.0, -0.06], [0.07, -0.06], [0.075, 0.03], [0.05, 0.08], [0.0, 0.1]], Transform3D.IDENTITY, 16)
			for i in 3:
				var t := P532.Kit532.new(); t.blade("a", 1.7); s.add(t, Transform3D(Basis(Vector3.UP, TAU * i / 3), Vector3(0, -0.06, 0))))
	# a guard round each rotor, held by the arms
	_add(n, _once("dr_guard", func(s):
		for c in [Vector3(-0.9, 0.1, -0.9), Vector3(0.9, 0.1, -0.9), Vector3(-0.9, 0.1, 0.9), Vector3(0.9, 0.1, 0.9)]:
			s.turn("a", [[0.585, 0.05], [0.61, 0.05], [0.615, 0.08], [0.615, 0.17], [0.6, 0.19], [0.585, 0.17], [0.585, 0.05]], Transform3D(Basis.IDENTITY, c), 36)
			for i in 3:
				var a := TAU * (i + 0.25) / 3
				s.tube("a", [c + Vector3(cos(a) * 0.05, 0.03, sin(a) * 0.05), c + Vector3(cos(a) * 0.35, 0.03, sin(a) * 0.35), c + Vector3(cos(a) * 0.6, 0.07, sin(a) * 0.6)], 0.014, 6)), dark)
