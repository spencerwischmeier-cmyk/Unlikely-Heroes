extends Node3D
## bounds395 (2026-12-14): where Vesk can and can't go is readable. The probe (bounds395_probe.gd,
## `--bounds395-probe=<dir>`) walks every edge of level 1 from a 3 m grid of floors and logs where what is drawn and
## what Vesk collides with disagree; Vesk then runs at each spot to confirm it. The fixes here make the look match the
## rule with existing pieces only (the yard's hazard paint, mats.gd hazard()), PC only (Device.phone() keeps the level
## as it was), `--no-bounds395` turns them off, `--bounds395-log` prints each piece:
##   - KERB_AT: a Vesk-only guard (rails31's ZONE_LAYER: late197, geo26, edge97 ...) that stops him at a deck edge with
##     no railing, kerb or wall in view gets a low hazard kerb along its foot (12 cm, deck side): the edge reads as
##     "stop here" before he bumps it.
##   - RIM_AT: where a drawn floor runs on past the real edge over a drop (a deck skin, a crane boom, a slab overhang:
##     it looks like floor and drops him), a flat hazard strip marks the real edge on the walkable side.
## No colliders, no lights, nothing raised more than 12 cm, nothing past the walkable edge: routes and gaps unchanged.

const Device := preload("res://scripts/device.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")
const M := preload("res://scripts/mats.gd")
const G967 := preload("res://scripts/level/g967/g967.gd")
const ZONE := 1 << 10

static var ON := not OS.get_cmdline_user_args().has("--no-bounds395")
## spots the fixes cover (the probe tags its finds near them "marked")
static var marks: Array[Vector3] = []

## probe EDGE/GUARD spots (Vesk stopped by a guard with nothing in view): every Vesk-only guard within KERB_R gets a kerb
const KERB_AT := [
	[106.0, 8.0, -40.5],   # Late197Guards<Level L1024 h0.9 past: drop -0.0 (drawn 1.1) b
	[-10.0, 2.0, -97.0],   # Spread_yard L1024 h0.9 past: drop -0.0 (drawn 0.0) blocker: 
]
const KERB_R := 1.6
const KERB_H := 0.12
const KERB_W := 0.22

## probe HOLE spots: [from floor point], [direction] - the real edge is found by stepping out along it
const RIM_AT := [
	[[-86.00, 4.80, 8.00], [-0.707, 0, 0.707]],   # drawn floor 4.83 Spread_west<Level goes on 1.2 m, none to st
	[[-74.00, 10.00, -58.00], [0.707, 0, 0.707]],   # drawn floor 10.25 Chaos_rubble<Level (MultiMesh) goes on 1.0
	[[-71.00, 10.00, -58.00], [0.707, 0, 0.707]],   # drawn floor 10.30 Chaos_rubble<Level (MultiMesh) goes on 1.5
	[[-47.00, 7.00, -118.00], [1.000, 0, 0.000]],   # drawn floor 7.17 - goes on 3.0 m, none to stand on (next 99.
	[[-32.00, -0.00, 143.00], [0.707, 0, 0.707]],   # drawn floor 0.03 Batch63<StaticBatches<Level goes on 2.0 m, 
	[[-14.00, -0.00, 98.00], [-0.707, 0, 0.707]],   # drawn floor 0.03 GroundDress119<Ground (MultiMesh) goes on 1
	[[-2.00, -0.00, 65.00], [0.707, 0, 0.707]],   # drawn floor -0.26 Level goes on 1.0 m, none to stand on (nex
	[[-2.00, -0.00, 74.00], [0.707, 0, -0.707]],   # drawn floor 0.06 Level goes on 1.0 m, none to stand on (next
	[[1.00, -0.00, 65.00], [0.707, 0, 0.707]],   # drawn floor -0.12 Level goes on 1.2 m, none to stand on (nex
	[[1.00, -0.00, 74.00], [0.707, 0, -0.707]],   # drawn floor -0.15 Level goes on 1.2 m, none to stand on (nex
	[[22.00, -0.00, -106.00], [0.707, 0, 0.707]],   # drawn floor 0.01 Spread_yard goes on 1.5 m, none to stand on
	[[43.00, 10.00, 122.00], [1.000, 0, 0.000]],   # drawn floor 10.25 Spread_junk goes on 1.0 m, none to stand o
	[[52.00, 23.00, -67.00], [1.000, 0, 0.000]],   # drawn floor 23.01 Batch451<StaticBatches<Level goes on 3.8 m
	[[82.00, 4.00, -4.00], [-0.707, 0, -0.707]],   # drawn floor 4.04 Batch288<StaticBatches<Level goes on 1.0 m,
	[[91.00, 4.51, 14.00], [0.000, 0, 1.000]],   # drawn floor 4.51 Spread_docks<Level goes on 1.2 m, none to s
	[[91.00, 4.51, 14.00], [0.000, 0, -1.000]],   # drawn floor 4.50 Spread_docks<Level goes on 1.2 m, none to s
	[[112.00, 9.00, -37.00], [0.000, 0, 1.000]],   # drawn floor 9.00 Mesh_0<jib_crane<D_jib_crane goes on 1.5 m,
	[[112.00, 9.00, -37.00], [1.000, 0, 0.000]],   # drawn floor 9.00 Mesh_0<jib_crane<D_jib_crane goes on 1.5 m,
	[[112.00, 9.00, -37.00], [0.000, 0, -1.000]],   # drawn floor 9.00 Mesh_0<jib_crane<D_jib_crane goes on 1.2 m,
	[[112.00, 9.00, -37.00], [-0.707, 0, -0.707]],   # drawn floor 9.00 Spread_docks<Level goes on 1.2 m, none to s
	[[145.00, 3.00, 41.00], [0.000, 0, 1.000]],   # drawn floor 3.00 Batch369<StaticBatches<Level goes on 1.2 m,
	[[145.00, 3.00, 41.00], [1.000, 0, 0.000]],   # drawn floor 3.00 Batch370<StaticBatches<Level goes on 1.0 m,
	[[145.00, 3.00, 41.00], [0.707, 0, -0.707]],   # drawn floor 3.00 Batch376<StaticBatches<Level goes on 1.0 m,
	[[145.00, 3.00, 41.00], [0.000, 0, -1.000]],   # drawn floor 3.00 Batch347<StaticBatches<Level goes on 1.0 m,
	[[145.00, 3.00, 41.00], [-0.707, 0, -0.707]],   # drawn floor 3.00 Batch347<StaticBatches<Level goes on 1.2 m,
	[[1.00, -0.00, 170.00], [1.000, 0, 0.000]],   # beta pass 55: junk_lookout, drawn floor 0.01 Spread_junk goes on 1.0 m (fell there in the beta's run)
	[[82.00, 4.00, -1.00], [-0.707, 0, -0.707]],   # beta pass 55: pier_b, next to the (80, 4, -6) strip, drawn floor 4.04 Batch288 goes on 3.0 m
]
const RIM_W := 2.4
const RIM_D := 0.3

var kerbed := {}
var t := 0.0
var tries := 0
var n_kerbs := 0
var n_rims := 0
const O632 := preload("res://scripts/level/o632/o632.gd")
var rim_done: Array = []
var log_on := OS.get_cmdline_user_args().has("--bounds395-log")

static func build(L) -> void:
	if not ON or Device.phone(): return
	marks.clear()
	for a in KERB_AT: marks.append(Vector3(a[0], a[1], a[2]))
	var n := Node3D.new(); n.set_script(load("res://scripts/level/bounds395/bounds395.gd")); n.name = "Bounds395"
	L.add_child(n)

static func marked(p: Vector3, r: float) -> bool:
	for m in marks:
		if m.distance_to(p) < r: return true
	return false

func _ready() -> void:
	process_priority = 900

## guards come up over the first seconds (late197 waits for the level, rails31 scans): look a few times, then stop
func _process(dt: float) -> void:
	t += dt
	if t < 6.0: return
	t = 0.0; tries += 1
	var ss := get_world_3d().direct_space_state
	var B := K.Batch.new()
	_kerbs(ss, B)
	if tries == 1: _rims(ss, B)
	if B.xfs.size() > 0: B.flush(self, false, 90.0)
	if tries >= 4:
		if log_on: print("[bounds395] %d kerbs, %d rims" % [n_kerbs, n_rims])
		set_process(false)

func _kerbs(ss: PhysicsDirectSpaceState3D, B) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new(); sph.radius = KERB_R
	q.shape = sph; q.collision_mask = ZONE
	for a in KERB_AT:
		var p := Vector3(a[0], a[1], a[2])
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
		for h in ss.intersect_shape(q, 16):
			var body := h.collider as CollisionObject3D
			if body == null or kerbed.has(body.get_instance_id()) or (body.collision_layer & 1) != 0: continue
			var cs := body.get_child(0) as CollisionShape3D if body.get_child_count() > 0 else null
			if cs == null or not (cs.shape is BoxShape3D): continue
			kerbed[body.get_instance_id()] = true
			_kerb(ss, B, cs.global_transform, (cs.shape as BoxShape3D).size)

## a hazard kerb along the guard's foot, on whichever side has the deck (the thin side of the box is across the edge)
func _kerb(ss: PhysicsDirectSpaceState3D, B, x: Transform3D, size: Vector3) -> void:
	var ax := 0 if size.x <= size.z else 2
	var across: Vector3 = x.basis.x if ax == 0 else x.basis.z
	var len: float = size.z * x.basis.z.length() if ax == 0 else size.x * x.basis.x.length()
	var foot: Vector3 = x.origin - x.basis.y * size.y * 0.5
	across.y = 0.0; across = across.normalized()
	var side := 0.0
	for sgn in [1.0, -1.0]:
		var at: Vector3 = foot + across * sgn * 0.45
		var hit := ss.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at + Vector3(0, -0.6, 0), 1))
		if not hit.is_empty(): side = sgn; foot.y = (hit.position as Vector3).y; break
	if side == 0.0: return
	var c: Vector3 = foot + across * side * (KERB_W * 0.5 + 0.02) + Vector3(0, KERB_H * 0.5, 0)
	var b := Basis(across, Vector3.UP, across.cross(Vector3.UP)).orthonormalized()   # z runs along the edge
	B.add("kerb", K.ubox(), M.hazard(), Transform3D(b.scaled_local(Vector3(KERB_W, KERB_H, len)), c))
	n_kerbs += 1
	if log_on: print("[bounds395] kerb %s len %.1f" % [c.snapped(Vector3.ONE * 0.1), len])

## the real edge: step out from the floor point until the collision floor drops away; a flat strip just inside it
func _rims(ss: PhysicsDirectSpaceState3D, B) -> void:
	for a in RIM_AT + G967.rims():
		var p := Vector3(a[0][0], a[0][1], a[0][2])
		var d := Vector3(a[1][0], 0, a[1][2]).normalized()
		var s := 0.0
		var y := p.y
		var rim := Vector3.INF
		while s < 4.0:
			var q: Vector3 = p + d * s
			var hit := ss.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.6, 0), q + Vector3(0, -0.8, 0), 1))
			if hit.is_empty() or absf((hit.position as Vector3).y - y) > 0.3: rim = p + d * (s - 0.05); break
			y = (hit.position as Vector3).y
			s += 0.05
		if rim == Vector3.INF: continue
		d = G967.square(ss, rim, d, y)
		# one strip per stretch of edge: a second spot on the same edge (same way out, strips would overlap) is skipped
		var dup := false
		for o in rim_done:
			if (o[0] as Vector3).distance_to(rim) < RIM_W and (o[1] as Vector3).dot(d) > 0.9: dup = true; break
		if dup: continue
		rim_done.append([rim, d])
		var c := Vector3(rim.x, y + 0.012, rim.z) - d * (RIM_D * 0.5)
		var b := Basis(d.cross(Vector3.UP).normalized(), Vector3.UP, -d)
		B.add(O632.stretch("rim", c), K.ubox(), M.hazard(), Transform3D(b.scaled_local(Vector3(RIM_W, 0.02, RIM_D)), c))
		n_rims += 1
		marks.append(rim)
		if log_on: print("[bounds395] rim %s" % c.snapped(Vector3.ONE * 0.1))
