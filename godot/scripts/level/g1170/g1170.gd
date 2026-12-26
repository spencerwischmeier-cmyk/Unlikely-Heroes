extends RefCounted
## g1170: the Junkyard and the Crane Bot arena up close, third look after g1030 and g1056. PC only; each part has its own switch,
## `--no-g1170` = all off.
##  pile    `--no-g1170-pile`: JK.pile() gives every piece a random height inside a cone, so pipes, tyres and drums hung in the air over
##          the scrap piles. Any piece that nothing below it holds sinks until it rests on the floor or on another piece. No piece goes up.
##  slag    `--no-g1170-slag`: the scrap blown against the arena's rails lay across the line of molten slag (two old tyres among it) and out
##          over the deck's edge. It lies between the slag, or the kerb, and the fighting floor now.
##  floor   `--no-g1170-floor`: the Junkyard's oil stains were flat dark discs with fourteen corners: now they have a stain's ragged, soft
##          rim. Its rust flecks were pale blobs, all of one size, like camouflage: their colour was read too bright on PC. Now they
##          have rust's own colour, with flecks of every size and rust powder between.
##  fence   `--no-g1170-fence`: the metal sheets on the Junkyard's fences were the scrap piles' body panel blown up to over 2 m, so its
##          beads were as wide as an arm and it looked like cloth or wax. Now they are corrugated sheets with a torn foot. Same places.
##  chain   `--no-g1170-chain`: the chain by the big half-buried gears was seven loose rings standing in the air with gaps between them.
##          Now it hangs over the engine block and runs on along the floor, link in link.
## Nothing runs per frame, no lights, one new texture (in place of look68's speck).
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1170")
static var PILE: bool = _on("pile")
static var SLAG: bool = _on("slag")
static var FLOOR: bool = _on("floor")
static var FENCE: bool = _on("fence")
static var CHAIN: bool = _on("chain")
static var stats := [0, 0, 0.0, 0]      # pieces, sunk, metres, microseconds

static func _on(part: String) -> bool: return ON and not OS.get_cmdline_user_args().has("--no-g1170-" + part)

# ------------------------------------------------------------------ pile
const STEP := 0.04
const FIRM := 0.8       # only this much of a piece's box counts, so that a corner's touch doesn't hold it up

## how many pieces each bucket of a batch holds
static func count(B) -> Dictionary:
	var d := {}
	for k in B.buckets: d[k] = B.buckets[k].xf.size()
	return d

## the pieces added to `B` since `had` are one pile standing on the floor at height `y`
static func settle(B, had: Dictionary, y: float, mesh: Callable) -> void:
	if not PILE: return
	var t0 := Time.get_ticks_usec(); var all := []
	for k: String in B.buckets:
		var box: AABB = mesh.call(k.get_slice("|", 0)).get_aabb()
		for i in range(had.get(k, 0), B.buckets[k].xf.size()):
			var t: Transform3D = B.buckets[k].xf[i]; var s := t.basis.get_scale(); var h := box.size * 0.5 * s * FIRM
			var b := t.basis.orthonormalized()
			all.append({ k = k, i = i, b = b, c = t * box.get_center(), h = h, r = h.length(), low = (absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z) / FIRM })
	all.sort_custom(func(p, q): return p.c.y - p.low < q.c.y - q.low)
	var done := []
	for p in all:
		var from: float = p.c.y; var near := []
		for q in done:
			if Vector2(p.c.x - q.c.x, p.c.z - q.c.z).length() < p.r + q.r: near.append(q)
		while p.c.y - p.low > y + 0.02:
			var rests := false
			for q in near: if q.c.y < p.c.y + 0.1 and _touch(p, q): rests = true; break
			if rests: break
			p.c.y -= STEP
		done.append(p); stats[0] += 1
		if p.c.y < from:
			B.buckets[p.k].xf[p.i].origin.y -= from - p.c.y; stats[1] += 1; stats[2] += from - p.c.y
	stats[3] += Time.get_ticks_usec() - t0

## do two turned boxes meet?
static func _touch(p: Dictionary, q: Dictionary) -> bool:
	var d: Vector3 = q.c - p.c
	if d.length_squared() > (p.r + q.r) * (p.r + q.r): return false
	var A: Basis = p.b; var Q: Basis = q.b
	var ax := [A.x, A.y, A.z, Q.x, Q.y, Q.z]
	for i in 3: for j in 3: ax.append(ax[i].cross(ax[3 + j]))
	for n: Vector3 in ax:
		if n.length_squared() < 1e-6: continue
		var a: float = absf(n.dot(A.x)) * p.h.x + absf(n.dot(A.y)) * p.h.y + absf(n.dot(A.z)) * p.h.z
		var b: float = absf(n.dot(Q.x)) * q.h.x + absf(n.dot(Q.y)) * q.h.y + absf(n.dot(Q.z)) * q.h.z
		if absf(n.dot(d)) > a + b: return false
	return true

# ------------------------------------------------------------------ slag
## the pieces of litter added to `B` since `had` are moved, whole, inside `r` (x, z). A piece longer than `r` is wide lies along it
static func tuck(B, had: Dictionary, r: Rect2, mesh: Callable) -> void:
	if not SLAG: return
	for k: String in B.buckets:
		var box: AABB = mesh.call(k.get_slice("|", 0)).get_aabb()
		for i in range(had.get(k, 0), B.buckets[k].xf.size()):
			var t: Transform3D = B.buckets[k].xf[i]; var e: AABB = t * box
			for turn in 6:
				if e.size.x <= r.size.x and e.size.z <= r.size.y: break
				t.basis = t.basis.rotated(Vector3.UP, 0.25); e = t * box
			t.origin.x += maxf(r.position.x - e.position.x, 0.0) - maxf(e.end.x - r.end.x, 0.0)
			t.origin.z += maxf(r.position.y - e.position.z, 0.0) - maxf(e.end.z - r.end.y, 0.0)
			B.buckets[k].xf[i] = t

# ------------------------------------------------------------------ floor
## `m`: look68's material for rust flecks
static func fleck(m: StandardMaterial3D) -> void:
	if not FLOOR or not ResourceLoader.exists("res://textures/g1170/speck.png"): return
	m.albedo_texture = load("res://textures/g1170/speck.png"); m.vertex_color_is_srgb = true

## junkyard's oil stain: its material `m` gets a soft mask; returns the shape to lay it on, or `disc` as it was. The mask is solid on
## the inner two thirds, so the shape is larger than the disc
static func stain(m: StandardMaterial3D, disc: Mesh) -> Mesh:
	var t: Texture2D = preload("res://scripts/level/stain504/stain504.gd").tex("look68", "blot") if FLOOR else null
	if t == null: return disc
	m.albedo_texture = t; m.render_priority = 3      # over look68's dust (2), as the disc was; zfight240 keeps the order
	var q := PlaneMesh.new(); q.size = Vector2(1.45, 1.45); q.center_offset = Vector3(0, 0.005, 0); return q

# ------------------------------------------------------------------ fence
const G647 := preload("res://scripts/level/g647/g647.gd")
const RIBS := 11          # waves across a sheet: about 0.17 m each on the fence
const FACETS := 4         # steps a wave
const ROWS := [-0.5, -0.44, -0.25, 0.0, 0.25, 0.47, 0.5]
static var _sheet: Mesh

static func off() -> float: return 0.08 if FENCE and G647.on() else 0.05      # its middle, metres from the fence
static func panel() -> String: return "sheet" if FENCE and G647.on() else "plate"

## junk_kit's mesh(): the fence's sheet, 1 x 1 m, ribs along x, its foot at -x; null for other kinds
static func mesh(kind: String) -> Mesh:
	if kind != "sheet": return null
	if _sheet == null: _sheet = _make_sheet()
	return _sheet

static func _ragged(j: int) -> float:       # how much is rusted away at the foot, and a corner bitten off
	return 0.012 + 0.03 * absf(sin(j * 1.9) * sin(j * 0.37 + 0.6)) + 0.05 * maxf(0.0, sin(j * 0.21 - 1.1)) + 0.13 * smoothstep(0.84, 1.0, j / float(RIBS * FACETS))

static func _rib(x: float, z: float) -> float:      # the ribs, and the sheet's own sag
	return 0.026 * sin(z * TAU * RIBS) + 0.018 * sin(x * 4.1 + z * 2.7)

static func _make_sheet() -> Mesh:
	var p := G647.Piece.new(); var nz := RIBS * FACETS + 1; var nx := ROWS.size()
	for side: float in [1.0, -1.0]:
		var first := p.v.size()
		for j in nz:
			var z := j / float(nz - 1) - 0.5
			for i in nx:
				var x: float = ROWS[i]
				if i < 2: x += _ragged(j) * (1.0 if i == 0 else 0.6)
				if i == nx - 1: x += 0.004 * sin(j * 2.3)
				var g := Vector3(_rib(x - 0.01, z) - _rib(x + 0.01, z), 0.02, _rib(x, z - 0.01) - _rib(x, z + 0.01))
				var top := sin(z * TAU * RIBS); var rim := i == 0 or i == nx - 1 or j == 0 or j == nz - 1
				p.vert(Vector3(x, _rib(x, z) - (0.0 if side > 0.0 else 0.012), z), g * side, Vector2(0.95 if rim else (0.3 if top > 0.6 else 0.05), 0.75 if top < -0.6 and not rim else (0.35 if i < 2 else 0.0)))
		for j in nz - 1: for i in nx - 1:
			var k := first + j * nx + i
			p.tri(k, k + 1, k + nx + 1); p.tri(k, k + nx + 1, k + nx)
	for x: float in [0.44, 0.0]:      # the screws, on the tops of the ribs
		for r in [0, 3, 7, 10]:
			var z: float = (r + 0.25) / RIBS - 0.5
			p.rivet(Vector3(x, _rib(x, z) - 0.002, z), Vector3.UP, 0.012, 0.008)
	return G647._finish(p.done(), null)

# ------------------------------------------------------------------ chain
## links along `path`, link in link; `put` takes each one's transform
static func chain(path: PackedVector3Array, size: float, put: Callable) -> void:
	var gap := 0.17 * size; var left := 0.0; var n := 0
	for i in path.size() - 1:
		var a := path[i]; var b := path[i + 1]; var far := a.distance_to(b); var d := (b - a) / far; var at := left
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK).normalized(); var up := side.cross(d)
		while at < far:
			var turn := Basis(side, up, -d) * Basis(Vector3.BACK, 0.35 + PI / 2 * (n % 2))      # each one lies half over the last
			put.call(Transform3D(turn.scaled_local(Vector3.ONE * size), a + d * at)); at += gap; n += 1
		left = at - far

## by the gear heap of look68, in its own space: down the engine block's front and along the floor to under the gear
const DRAPE := [Vector3(0.30, 0.70, 0.85), Vector3(0.28, 0.77, 1.0), Vector3(0.26, 0.77, 1.34), Vector3(0.24, 0.66, 1.42), Vector3(0.22, 0.10, 1.42), Vector3(0.12, 0.05, 1.5),
	Vector3(-0.15, 0.05, 1.52), Vector3(-0.4, 0.05, 1.4), Vector3(-0.62, 0.05, 1.2), Vector3(-0.9, 0.05, 1.12), Vector3(-1.15, 0.05, 1.25)]
static func drape(put: Callable) -> void: chain(PackedVector3Array(DRAPE), 1.1, put)
