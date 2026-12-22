extends RefCounted
## Gadget locks (locks36): doors, hatches and wall panels you can see on an early planet but only open with a
## gadget from a later one. Per-level data plus this builder; the live part (Dodger's quip on approach, the save,
## opening) is systems/gadget_locks.gd. Any level registers its locks while it builds:
##
##   GadgetLocks.place(L, { id = "sky_vault", gadget = "pulse_key", kind = "door", pos = ..., yaw = ...,
##       size = Vector2(2.6, 3.0), lift = 1.2,           # the hasp bar's width and height above pos
##       door = <the door prop or node to swing open>, hinge = 1 (-1: the other way),
##       pad_scale = 1.5,                                # the padlock's size (1: about 0.8 m wide)
##       blockers = [<CollisionShape3D>...],             # disabled when it opens (default: the door's own shapes)
##       rewards = [{ kind = "page", id = "p1" }, { kind = "nibs", n = 3 }],
##       quips = [[speaker, text, voice id or ""], ...] })   # Dodger's lines on approach, in order (the last repeats)
##
## kinds: "door" (a hasp bar across it with a padlock), "hatch" (the same lying flat on the floor), "panel"
## (a framed plate on a wall with the padlock in the middle). Every padlock carries the gadget's glyph on a dark
## screen and a slow red status light; the glyph teases what opens it without naming it (GADGETS below).
## A pickup spot (L.pickup_spots) with `lock = "<id>"` is held back by systems/collectibles.gd until the lock is
## open, then dropped where it was meant to be.
## The save: Game.data.locks["<level>:<id>"] = true once open (is_open()). Opening: systems/gadget_locks.gd
## open(id) (the hook a later gadget calls), or by walking up with the gadget owned (Game.has(gadget)).
## Meshes and materials are made once and shared (no instance uniforms, nothing per frame).

## glyph: the shape on the padlock's screen; color: its glow. Ids follow the plan's gadget list.
const GADGETS := {
	pulse_key = { glyph = "pulse", color = Color(0.35, 0.95, 1.0) },       # level 2
	gust_fan = { glyph = "swirl", color = Color(0.7, 1.0, 0.75) },         # level 3
	brine_bubble = { glyph = "bubble", color = Color(0.45, 0.7, 1.0) },    # level 5
	thermo_shell = { glyph = "flame", color = Color(1.0, 0.55, 0.2) },     # level 7
	scuttle_rig = { glyph = "mesh", color = Color(1.0, 0.85, 0.2) },       # level 8
	signal_tuner = { glyph = "bars", color = Color(1.0, 0.5, 0.9) },       # level 10
	updraft_wings = { glyph = "wings", color = Color(0.85, 0.95, 1.0) },   # level 11
	pink_slip = { glyph = "slip", color = Color(1.0, 0.55, 0.78) },        # level 13
}
const M := preload("res://scripts/mats.gd")
const P40 := preload("res://scripts/perf40.gd")
const L522 := preload("res://scripts/level/lock522/lock522.gd")
const LOCKED_RED := Color(1.0, 0.22, 0.15)
const READY_GREEN := Color(0.4, 1.0, 0.5)

static var _mesh := {}
static var _mat := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-locks36")

static func key(id: String) -> String:
	return "%s:%s" % [Game.data.get("level", "skyharbor"), id]

static func is_open(id: String) -> bool:
	var d = Game.data.get("locks", {})
	return d is Dictionary and bool(d.get(key(id), false))

static func set_open(id: String, open: bool) -> void:
	var d = Game.data.get("locks", {})
	if not (d is Dictionary): d = {}
	if open: d[key(id)] = true
	else: d.erase(key(id))
	Game.data["locks"] = d

## the level's locks (Array of the dictionaries given to place(), each with its built node under "node")
static func list(L: Node) -> Array:
	return L.get_meta("gadget_locks", []) if L else []

static func place(L: Node3D, lock: Dictionary) -> Node3D:
	var root := Node3D.new(); root.name = "GadgetLock_" + str(lock.id)
	L.add_child(root)
	root.position = lock.pos; root.rotation.y = float(lock.get("yaw", 0.0))
	var g: Dictionary = GADGETS.get(lock.gadget, { glyph = "", color = Color(0.9, 0.9, 0.9) })
	var size: Vector2 = lock.get("size", Vector2(2.4, 2.4))
	var kind: String = lock.get("kind", "door")
	var lift := float(lock.get("lift", size.y * 0.45))
	var body := Node3D.new(); body.name = "Lock"; root.add_child(body)
	match kind:
		"hatch":
			body.rotation.x = -PI / 2; body.position.y = 0.06
			_hasp(body, size, 0.0, true)
		"panel":
			body.position.y = lift
			_box(body, Vector3(0, 0, -0.04), Vector3(size.x, size.y, 0.08), _m("steel"))
			for s in [-1, 1]:
				_box(body, Vector3(s * (size.x / 2 - 0.05), 0, 0.02), Vector3(0.1, size.y, 0.06), _m("hazard"))
				_box(body, Vector3(0, s * (size.y / 2 - 0.05), 0.02), Vector3(size.x, 0.1, 0.06), _m("hazard"))
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_box(body, Vector3(c.x * (size.x / 2 - 0.2), c.y * (size.y / 2 - 0.2), 0.04), Vector3(0.12, 0.12, 0.06), _m("bolt"))
		_:
			_hasp(body, size, lift, false)
	var pad := _padlock(body, Vector3(0, 0 if kind == "hatch" else (lift if kind == "door" else 0.0), 0.16), g)
	if kind == "panel": pad.position = Vector3(0, 0, 0.12)
	pad.scale = Vector3.ONE * float(lock.get("pad_scale", 1.0))
	if P40.phone():   # perf40: one mesh per material for the hasp and one for the padlock (they move apart when it opens),
		# once the level's look passes have restyled their pieces (a restyled piece with per-piece values stays apart)
		(func():
			if is_instance_valid(pad) and is_instance_valid(body): P40.merge_meshes(pad); P40.merge_meshes(body, [pad])).call_deferred()
	lock["node"] = root
	lock["pad"] = pad
	lock["light"] = pad.get_meta("light")
	var all: Array = L.get_meta("gadget_locks", [])
	all.append(lock)
	L.set_meta("gadget_locks", all)
	return root

## a heavy bar across the opening, held by a bracket at each end
static func _hasp(body: Node3D, size: Vector2, y: float, flat: bool) -> void:
	_box(body, Vector3(0, y, 0.06), Vector3(size.x + 0.3, 0.26, 0.12), _m("steel"))
	_box(body, Vector3(0, y + 0.08, 0.125), Vector3(size.x + 0.3, 0.05, 0.02), _m("hazard"))
	for s in [-1, 1]:
		_box(body, Vector3(s * (size.x / 2 + 0.05), y, 0.08), Vector3(0.3, 0.55, 0.2), _m("dark"))
		for k in [-1, 1]:
			if L522.ON: L522.bolt(body, Vector3(s * (size.x / 2 + 0.05), y + k * 0.17, 0.19), Vector3(0.09, 0.09, 0.04), _m("bolt"))
			else: _box(body, Vector3(s * (size.x / 2 + 0.05), y + k * 0.17, 0.19), Vector3(0.09, 0.09, 0.04), _m("bolt"))
	if flat:   # a second strap crosswise
		_box(body, Vector3(0, y, 0.05), Vector3(0.26, size.y + 0.3, 0.1), _m("steel"))

## the padlock: a chunky brass body, a steel shackle over the bar, a dark screen with the gadget glyph and a
## status light
static func _padlock(body: Node3D, at: Vector3, g: Dictionary) -> Node3D:
	var pad := Node3D.new(); pad.name = "Padlock"; pad.position = at; body.add_child(pad)
	var sh := MeshInstance3D.new(); sh.mesh = _torus(); sh.material_override = _m("steel")
	sh.rotation.x = PI / 2; sh.position = Vector3(0, 0.36, 0.02); pad.add_child(sh)
	_box(pad, Vector3(0, -0.05, 0.08), Vector3(0.78, 0.7, 0.26), _m("brass"))
	_box(pad, Vector3(0, -0.05, 0.215), Vector3(0.56, 0.44, 0.02), _m("screen"))
	_box(pad, Vector3(0, 0.27, 0.215), Vector3(0.62, 0.04, 0.02), _m("dark"))
	var gl := Node3D.new(); gl.position = Vector3(0, -0.05, 0.23); pad.add_child(gl)
	_glyph(gl, str(g.glyph), g.color)
	var light := MeshInstance3D.new(); light.mesh = _sphere(); light.position = Vector3(0.27, 0.2, 0.22)
	var lm := M.glow(LOCKED_RED, 3.0); light.material_override = lm   # one per lock: the system pulses it
	pad.add_child(light)
	L522.face(pad, _m("dark"), _m("bolt"))
	pad.set_meta("light", lm)
	return pad

## the gadget glyph, about 0.4 x 0.3, drawn with glowing sticks
static func _glyph(at: Node3D, glyph: String, c: Color) -> void:
	var m := _glow_mat(c)
	match glyph:
		"pulse":   # a heartbeat line
			var pts := [Vector2(-0.22, 0), Vector2(-0.09, 0), Vector2(-0.04, 0.12), Vector2(0.02, -0.13), Vector2(0.07, 0.05), Vector2(0.1, 0), Vector2(0.22, 0)]
			for i in pts.size() - 1: _stick(at, m, pts[i], pts[i + 1])
		"swirl":   # three fan blades
			for i in 3:
				var a := i * TAU / 3
				_stick(at, m, Vector2.ZERO, Vector2(cos(a), sin(a)) * 0.08)
				_stick(at, m, Vector2(cos(a), sin(a)) * 0.08, Vector2(cos(a + 0.9), sin(a + 0.9)) * 0.15)
		"bubble":
			for i in 10:
				var a0 := i * TAU / 10; var a1 := (i + 1) * TAU / 10
				_stick(at, m, Vector2(cos(a0), sin(a0)) * 0.12, Vector2(cos(a1), sin(a1)) * 0.12, 0.025)
			_stick(at, m, Vector2(-0.06, 0.05), Vector2(-0.03, 0.08), 0.025)
		"flame":
			var f := [Vector2(-0.08, -0.12), Vector2(-0.1, 0.0), Vector2(-0.02, 0.14), Vector2(0.0, 0.03), Vector2(0.05, 0.1), Vector2(0.09, -0.02), Vector2(0.08, -0.12), Vector2(-0.08, -0.12)]
			for i in f.size() - 1: _stick(at, m, f[i], f[i + 1], 0.03)
		"mesh":
			for k in 3:
				_stick(at, m, Vector2(-0.12 + k * 0.12, -0.12), Vector2(-0.12 + k * 0.12, 0.12), 0.025)
				_stick(at, m, Vector2(-0.14, -0.1 + k * 0.1), Vector2(0.14, -0.1 + k * 0.1), 0.025)
		"bars":
			for k in 4: _stick(at, m, Vector2(-0.12 + k * 0.08, -0.12), Vector2(-0.12 + k * 0.08, -0.12 + 0.06 * (k + 1)), 0.04)
		"wings":
			_stick(at, m, Vector2(0, -0.06), Vector2(-0.16, 0.08)); _stick(at, m, Vector2(0, -0.06), Vector2(0.16, 0.08))
			_stick(at, m, Vector2(0, 0.04), Vector2(-0.12, 0.14)); _stick(at, m, Vector2(0, 0.04), Vector2(0.12, 0.14))
		"slip":
			var s := [Vector2(-0.1, -0.13), Vector2(0.1, -0.13), Vector2(0.1, 0.07), Vector2(0.04, 0.13), Vector2(-0.1, 0.13), Vector2(-0.1, -0.13)]
			for i in s.size() - 1: _stick(at, m, s[i], s[i + 1], 0.025)
		_:
			_stick(at, m, Vector2(0, -0.12), Vector2(0.12, 0)); _stick(at, m, Vector2(0.12, 0), Vector2(0, 0.12))
			_stick(at, m, Vector2(0, 0.12), Vector2(-0.12, 0)); _stick(at, m, Vector2(-0.12, 0), Vector2(0, -0.12))

static func _stick(at: Node3D, m: Material, a: Vector2, b: Vector2, w := 0.035) -> void:
	var d := b - a
	var mi := MeshInstance3D.new(); mi.mesh = _unit(); mi.material_override = m
	mi.position = Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, 0)
	mi.rotation.z = atan2(d.y, d.x); mi.scale = Vector3(d.length() + w, w, 0.012)
	L522.stroke(at, mi, a, b, w)
	at.add_child(mi)

# ---------------------------------------------------------------- shared meshes and materials
static func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = _unit(); mi.material_override = m
	mi.position = pos; mi.scale = size
	L522.soften(mi, size)     # lock522: rounded edges
	parent.add_child(mi)
	return mi

static func _unit() -> BoxMesh:
	if not _mesh.has("box"): _mesh.box = BoxMesh.new()
	return _mesh.box

static func _torus() -> TorusMesh:
	if not _mesh.has("torus"):
		var t := TorusMesh.new(); t.inner_radius = 0.2; t.outer_radius = 0.29; t.rings = 16; t.ring_segments = 8
		L522.round_ring(t, 16)
		_mesh.torus = t
	return _mesh.torus

static func _sphere() -> SphereMesh:
	if not _mesh.has("sphere"):
		var s := SphereMesh.new(); s.radius = 0.055; s.height = 0.11; s.radial_segments = 10; s.rings = 5
		L522.round_ball(s)
		_mesh.sphere = s
	return _mesh.sphere

static func _m(n: String) -> Material:
	if not _mat.has(n):
		match n:
			"steel": _mat[n] = M.metal(Color(0.34, 0.37, 0.42))
			"dark": _mat[n] = M.metal(Color(0.16, 0.17, 0.2))
			"bolt": _mat[n] = M.chrome()
			"brass": _mat[n] = M.brass()
			"hazard": _mat[n] = M.hazard()
			"screen":
				var s := M.std(Color(0.04, 0.06, 0.08), 0.2, 0.25); _mat[n] = s
			_: _mat[n] = M.std(Color(0.5, 0.5, 0.5))
	return _mat[n]

static func _glow_mat(c: Color) -> Material:
	var k := "glow_" + c.to_html()
	if not _mat.has(k): _mat[k] = M.glow(c, 2.6)
	return _mat[k]

static func material(n: String) -> Material:
	return _m(n)
