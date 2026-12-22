extends RefCounted
## vault574: the locked bank vault on the Dock Plaza and what is seen through its barred window. `--no-vault574` turns it off.
##  - The room is sealed until a later planet's gadget opens it, but its floor counted as open plaza: a crashed skycar, cones,
##    rubble, a vending machine, shutters and a planter stood in there, and the fruit crate moment (event78) could never be
##    played; a citizen or two could turn up in there too. `sealed()` keeps the moment and the crowd out, on every tier. On PC the look64 pieces are
##    not built there and the scattered ones are hidden (they are placed by shared random numbers, so they stay in the count).
##  - PC only: the window frame, bars, plinth, page stand, nibs and deposit boxes get finished shapes at the size of
##    the boxes they replace (areas/w_locks36.gd asks for them by name).
const T530 := preload("res://scripts/level/trim530/trim530.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Market547 := preload("res://scripts/level/trim530/market547.gd")
const Device := preload("res://scripts/device.gd")

const ROOM := AABB(Vector3(11.2, -0.5, 37.2), Vector3(9.6, 5.0, 7.6))       # inside its four walls, under the roof
const FROM := ["Chaos_scatter_plaza", "React71", "React73"]                 # who scatters on the plaza's floor

static var ON := not OS.get_cmdline_user_args().has("--no-vault574")

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func sealed(p: Vector3) -> bool:
	return ON and ROOM.has_point(p)

## for look64's own pieces: nothing on or in the vault's inner faces
static func shut(p: Vector3) -> bool:
	return on() and ROOM.grow(0.02).has_point(p)

# ------------------------------------------------------------------ the scattered things
## hides what the scatterers put in the room; they finish at different times in the first seconds, so it looks a few times
class Sweep extends Node:
	const AT := [0.5, 1.5, 3.0, 6.0, 12.0, 20.0]
	var _t := 0.0
	var _k := 0
	var hidden := 0

	func _process(dt: float) -> void:
		_t += dt
		if _t < AT[_k]: return
		_k += 1
		for n: String in FROM:
			var r := get_parent().get_node_or_null(n)
			if r: for c in r.get_children(): _hide(c)
		if _k == AT.size():
			if OS.get_cmdline_user_args().has("--vault574-log"): print("[vault574] hidden in the vault: %d" % hidden)
			queue_free()

	func _hide(c: Node) -> void:
		if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh:
			var mm := (c as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if t.basis.determinant() != 0.0 and ROOM.has_point((c as Node3D).global_transform * t.origin):
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), t.origin)); hidden += 1
		elif c is Node3D and (c as Node3D).visible and ROOM.has_point((c as Node3D).global_position):
			(c as Node3D).visible = false; hidden += 1

static func sweep(L: Node) -> void:
	if not on(): return
	var s := Sweep.new(); s.name = "Vault574"; L.add_child(s)

# ------------------------------------------------------------------ the shapes
## the finished shape called `what` filling a box of `s`, or null for the plain box. The street is on the -z side.
static func shape(what: String, s: Vector3) -> Mesh:
	if what == "" or not on(): return null
	return T530._once("vault_%s_%s" % [what, s], func() -> Mesh:
		match what:
			"frame": return _frame(s)
			"sill": return _sill(s)
			"plinth": return _plinth(s)
			"velvet": return _velvet(s)
			"easel": return _easel()
			"tray": return _tray(s)
			"box": return _deposit(s)
			"strap": return T530._join([[T530._soft(s * 0.5, 0.012), T530._at(), 1.0]])
			"bar": return Look501._lathe("vault_bar", [0.0, -s.y / 2, 0.062, -s.y / 2, 0.062, -s.y / 2 + 0.03, 0.05, -s.y / 2 + 0.05, 0.04, -s.y / 2 + 0.07,
				0.04, -0.09, 0.052, -0.075, 0.062, -0.045, 0.062, 0.045, 0.052, 0.075, 0.04, 0.09,
				0.04, s.y / 2 - 0.07, 0.05, s.y / 2 - 0.05, 0.062, s.y / 2 - 0.03, 0.062, s.y / 2, 0.0, s.y / 2], 14)
			"nib": return _nib(s)
		return null)

## a moulding: a flat bed, a rounded bead along the opening and domed bolts
static func _frame(s: Vector3) -> Mesh:
	var p := [[T530._soft(Vector3(s.x, s.y, s.z * 0.8) * 0.5, 0.016), T530._at(Vector3(0, 0, s.z * 0.1)), 1.0]]
	var lie := s.x > s.y; var n := maxi(2, roundi(maxf(s.x, s.y) / 0.5))
	var bead := Vector3(s.x * 0.5 - 0.02, 0.022, 0.022) if lie else Vector3(0.022, s.y * 0.5 - 0.02, 0.022)
	for k in [-1.0, 1.0]:
		var o := Vector3(0, k * (s.y * 0.5 - 0.026), 0) if lie else Vector3(k * (s.x * 0.5 - 0.026), 0, 0)
		p.append([T530._soft(bead, 0.02), T530._at(o + Vector3(0, 0, -s.z * 0.3 - 0.008)), 1.0])
	for i in n:
		var t := (i + 0.5) / n - 0.5
		p.append([_dome(), T530._at(Vector3(t * s.x if lie else 0.0, 0.0 if lie else t * s.y, -s.z * 0.3), Vector3(-PI / 2, 0, 0)), 1.0])
	return T530._join(p)

static func _dome() -> Mesh:
	return Look501._lathe("vault_dome", [0.024, -0.004, 0.024, 0.004, 0.019, 0.012, 0.01, 0.017, 0.0, 0.0185], 10)

static func _sill(s: Vector3) -> Mesh:
	return T530._join([[T530._soft(Vector3(s.x * 0.5, s.y * 0.24, s.z * 0.5), 0.02), T530._at(Vector3(0, s.y * 0.26, 0)), 1.0],
		[T530._soft(Vector3(s.x * 0.5 - 0.03, s.y * 0.17, s.z * 0.44), 0.016), T530._at(Vector3(0, -s.y * 0.1, s.z * 0.06)), 1.0],
		[T530._soft(Vector3(s.x * 0.5 - 0.06, s.y * 0.15, s.z * 0.38), 0.014), T530._at(Vector3(0, -s.y * 0.35, s.z * 0.12)), 1.0]])

## a cabinet: a stepped foot, a cornice and framed panels on its four sides
static func _plinth(s: Vector3) -> Mesh:
	var h := s * 0.5
	var p := [[T530._bx(s.x - 0.1, s.y - 0.02, s.z - 0.1), T530._at(), 0.8], [T530._soft(Vector3(h.x, 0.06, h.z), 0.015), T530._at(Vector3(0, -h.y + 0.06, 0)), 1.0],
		[T530._soft(Vector3(h.x - 0.02, 0.025, h.z - 0.02), 0.015), T530._at(Vector3(0, -h.y + 0.14, 0)), 1.0], [T530._soft(Vector3(h.x, 0.035, h.z), 0.015), T530._at(Vector3(0, h.y - 0.035, 0)), 1.0]]
	for f in 4:
		var w := (h.x if f % 2 == 0 else h.z) - 0.05; var d := (h.z if f % 2 == 0 else h.x) - 0.045
		var t := T530._at(Vector3.ZERO, Vector3(0, f * PI / 2, 0))
		var cells := 2 if f % 2 == 0 else 1
		for y in [-0.29, 0.38]: p.append([T530._soft(Vector3(w, 0.045, 0.014), 0.008), t * T530._at(Vector3(0, y, d)), 1.0])
		for i in cells + 1: p.append([T530._soft(Vector3(0.045, 0.38, 0.013), 0.008), t * T530._at(Vector3(lerpf(-w + 0.045, w - 0.045, float(i) / cells), 0.045, d)), 1.0])
	return T530._join(p)

## a cloth over the top, its hem hanging in folds
static func _velvet(s: Vector3) -> Mesh:
	return T530._join([[T530._sheet(func(u: float, v: float) -> Vector3:
		var d := maxf(maxf(absf(u), absf(v)), 0.0001); var out := clampf((d - 0.72) / 0.28, 0.0, 1.0)
		var e := Vector2(u, v) / d * minf(d / 0.72, 1.0)                       # out to the edge, then straight down
		var fold := sin((u * 1.7 - v * 1.3) * 11.0) * out
		var r := 1.0 + 0.012 * out + 0.018 * fold
		return Vector3(-e.x * s.x * 0.5 * r, s.y * 0.5 - 0.2 * out - 0.018 * fold * out + 0.012 * (1.0 - out) * sin(u * 3.0) * cos(v * 2.0) * (1.0 - d), e.y * s.z * 0.5 * r), 44, 32), T530._at(), 1.0]])

## stands on the cloth and holds the leaning page (the page leans back by 0.2)
static func _easel() -> Mesh:
	var p := [[T530._soft(Vector3(0.17, 0.008, 0.03), 0.006), T530._at(Vector3(0, -0.092, -0.165), Vector3(0.2, 0, 0)), 1.0],
		[T530._soft(Vector3(0.17, 0.014, 0.006), 0.005), T530._at(Vector3(0, -0.08, -0.198), Vector3(0.2, 0, 0)), 1.0]]
	for k in [-1.0, 1.0]:
		p.append([Look501._wire("vault_leg%d" % k, [Vector3(k * 0.17, -0.142, -0.205), Vector3(k * 0.13, -0.08, -0.135), Vector3(k * 0.02, 0.3, -0.055), Vector3(k * 0.02, 0.33, -0.05)], 0.011), T530._at(), 1.0])
		p.append([_dome(), T530._at(Vector3(k * 0.17, -0.142, -0.205)), 1.0])
	p.append([Look501._wire("vault_prop", [Vector3(0, 0.3, -0.045), Vector3(0, 0.05, 0.05), Vector3(0, -0.142, 0.15)], 0.011), T530._at(), 1.0])
	p.append([Look501._wire("vault_brace", [Vector3(-0.075, 0.11, -0.095), Vector3(0.075, 0.11, -0.095)], 0.009), T530._at(), 1.0])
	return T530._join(p)

static func _tray(s: Vector3) -> Mesh:
	var p := [[T530._bx(s.x - 0.02, 0.012, s.z - 0.02), T530._at(Vector3(0, -s.y / 2 + 0.008, 0)), 1.0]]
	for k in [-1.0, 1.0]:
		p.append([T530._soft(Vector3(s.x / 2, s.y / 2, 0.012), 0.008), T530._at(Vector3(0, 0, k * (s.z / 2 - 0.012))), 1.0])
		p.append([T530._soft(Vector3(0.012, s.y / 2, s.z / 2), 0.008), T530._at(Vector3(k * (s.x / 2 - 0.012), 0, 0)), 1.0])
		p.append([Look501._wire("vault_grip", [Vector3(0, 0, -0.05), Vector3(0.03, 0.008, -0.035), Vector3(0.03, 0.008, 0.035), Vector3(0, 0, 0.05)], 0.006), T530._at(Vector3(k * s.x / 2, 0.004, 0), Vector3(0, 0.0 if k > 0.0 else PI, 0)), 1.0])
	return T530._join(p)

## a pen nib: two sprung halves with the slit between them, the point up
static func _nib(s: Vector3) -> Mesh:
	var p := []
	for k in [-1.0, 1.0]:
		p.append([T530._sheet(func(u: float, v: float) -> Vector3:
			var t := v * 0.5 + 0.5; var a: float = (u * 0.5 + 0.5) if k > 0.0 else (u * 0.5 - 0.5)
			var w := s.x * 0.5 * (lerpf(0.55, 1.0, smoothstep(0.15, 0.45, t)) if t < 0.45 else 1.0 - 0.97 * pow((t - 0.45) / 0.55, 0.8))
			var gap := 0.0012 + 0.005 * exp(-pow((t - 0.45) / 0.03, 2.0))        # the breather hole
			return Vector3(k * maxf(absf(a) * w, gap), (t - 0.5) * s.y, -s.z * 0.5 * (1.0 - a * a * 1.6)), 5, 14), T530._at(), 1.0])
	return T530._join(p)

## a deposit box's door: a raised rim, two locks one above the other, a pull ring and a blank number plate
static func _deposit(s: Vector3) -> Mesh:
	var h := s * 0.5
	var p := [[T530._bx(s.x, s.y, s.z * 0.5), T530._at(Vector3(0, 0, s.z * 0.25)), 1.0], [T530._bx(s.x - 0.26, s.y - 0.26, 0.03), T530._at(Vector3(0, 0, -0.004)), 1.0]]
	for k in [-1.0, 1.0]:
		p.append([T530._bx(s.x, 0.07, s.z), T530._at(Vector3(0, k * (h.y - 0.035), 0)), 1.0])
		p.append([T530._bx(0.07, s.y - 0.14, s.z), T530._at(Vector3(k * (h.x - 0.035), 0, 0)), 1.0])
		p.append([Look501._lathe("vault_lock", [0.062, -0.004, 0.062, 0.014, 0.052, 0.022, 0.034, 0.022, 0.03, 0.008, 0.0, 0.008], 14), T530._at(Vector3(0.25, k * 0.085 - 0.07, -0.018), Vector3(-PI / 2, 0, 0)), 1.0])
		p.append([_dome(), T530._at(Vector3(k * 0.13, 0.19, -0.022), Vector3(-PI / 2, 0, 0)), 1.0])
	p.append([T530._bx(0.32, 0.1, 0.012), T530._at(Vector3(0, 0.19, -0.022)), 1.0])
	var ring := []
	for i in 13: var a := TAU * i / 12.0; ring.append(Vector3(sin(a) * 0.05, -0.05 + cos(a) * 0.05, 0))
	p.append([Look501._wire("vault_ring", ring, 0.009), T530._at(Vector3(-0.22, -0.02, -0.034), Vector3(-0.12, 0, 0)), 1.0])
	p.append([_dome(), T530._at(Vector3(-0.22, -0.02, -0.024), Vector3(-PI / 2, 0, 0)), 1.0])
	return T530._join(p)

## the page: paper with a lifted corner in place of a flat card (its printed lines stay)
static func page(q: MeshInstance3D) -> void:
	if not on(): return
	q.mesh = T530._once("vault_page", func() -> Mesh: return T530._join([[Market547.bill(), Transform3D(Basis.from_scale(Vector3(0.45, 0.6, 1.0)), Vector3.ZERO), 1.0]]))
	q.position.z = -0.005
