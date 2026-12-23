extends Node
## mach230 (2026-12-11, living world): existing machinery that stood frozen now runs, slowly and visually only.
## The scans (`--mach230-scan`, `--mach230-models`) found nearly every crane, fan, rotor, gantry trolley, generator, dish and
## belt in level 1 already moving (docks/anim.gd, kit animations, move116, life163, yard_life). What was left still:
##   Depot 7 dock crane   (D_dock_crane, one Meshy mesh: lattice tower + slewing cab and boom). Its mesh is split at the
##                        slewing ring into two copies of the same geometry (no new model): the tower stays, the cab and
##                        boom slew to a new heading, pause, slew again. The quiet docks_crane_whir plays when it starts
##                        to move and Vesk is near. Its collider (a box round the whole crane) never moves.
## Left alone on purpose: the three story turbines (stalled until the TURBINES ONLINE job, then anim/level spin them), the
## depot's LINE 1 / LINE 2 belts (they carry Vesk), the Crane Yard gate doors, the mast relay dish (the mast job aligns it),
## the event78 hoist and pinwheels (they react to Vesk), wrecked and parked vehicles, cable spools, smelters.
## PC only (phones keep the whole crane as it was). Sleeps beyond WAKE m. `--no-mach230` leaves it out,
## `--mach230-log` prints what it set up, `--m230-pose=<deg>` holds every slew at that angle (dev stills).
const Device := preload("res://scripts/device.gd")
const Anim := preload("res://scripts/level/docks/anim.gd")
const WAKE := 110.0          # big and seen from far off across the docks
const SLEW_SPEED := 0.11     # rad/s at full speed (~6 deg/s, a heavy crane)
var L
var items: Array = []
var awake := false
var _scan := 0.0
var _pose := INF
var _rng := RandomNumberGenerator.new()

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-mach230")

func _ready() -> void:
	_rng.seed = 230
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m230-pose="): _pose = deg_to_rad(float(a.substr(12)))
	_setup.call_deferred()

func _setup() -> void:
	# after every build and late pass has run (pop222 / look_trim tune the mesh first)
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var c: Node = L.find_child("D_dock_crane", true, false)
	if c: _slewer(c as Node3D, 0.30, 0.65, 2)
	if OS.get_cmdline_user_args().has("--mach230-log"):
		for it in items: print("[mach230] slewing ", it.name, " pivot ", (it.pivot as Vector3).snapped(Vector3.ONE * 0.01), " top tris ", it.tris)

## Split the crane's mesh at `cut` (a fraction of its height): triangles above go to a copy that slews about the tower's
## axis. `amp` is the furthest it slews either way (rad).
func _slewer(holder: Node3D, cut: float, amp: float, min_tris: int) -> void:
	var mis := holder.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty(): return
	var mi := mis[0] as MeshInstance3D
	var mesh := mi.mesh
	if mesh == null or mesh.get_surface_count() != 1: return
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if v.is_empty() or idx.is_empty(): return
	var ab := mesh.get_aabb()
	var y_cut := ab.position.y + ab.size.y * cut
	# the tower's axis: the middle of everything in the band just under the cut
	var mn := Vector2(INF, INF); var mx := Vector2(-INF, -INF)
	for p in v:
		if p.y < y_cut and p.y > y_cut - ab.size.y * 0.15:
			mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.z)); mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.z))
	if mn.x == INF: return
	var pivot := Vector3((mn.x + mx.x) * 0.5, y_cut, (mn.y + mx.y) * 0.5)
	var lo := PackedInt32Array(); var hi := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var cy := (v[idx[t]].y + v[idx[t + 1]].y + v[idx[t + 2]].y) / 3.0
		var dst := hi if cy > y_cut else lo
		dst.append(idx[t]); dst.append(idx[t + 1]); dst.append(idx[t + 2])
	if hi.size() / 3 < min_tris or lo.is_empty(): return
	var mat := mi.get_active_material(0)
	var mk := func(ix: PackedInt32Array) -> ArrayMesh:
		var a2: Array = preload("res://scripts/level/o735/o735.gd").part(arr, ix)     # o735: only the corners it uses
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		am.surface_set_material(0, mesh.surface_get_material(0))
		return am
	var top := mi.duplicate(0) as MeshInstance3D
	top.name = "Mach230Slew"
	top.mesh = mk.call(hi)
	mi.mesh = mk.call(lo)
	if mat and mi.material_override == null and mi.get_surface_override_material(0) != null:
		top.set_surface_override_material(0, mat)
	mi.get_parent().add_child(top)
	var it := { name = String(holder.name), mi = mi, top = top, base = mi.transform, pivot = pivot, tris = hi.size() / 3,
		amp = amp, ang = 0.0, from = 0.0, to = 0.0, t = 0.0, dur = 0.0, hold = 1.5, at = holder.global_position + Vector3(0, 10, 0) }
	items.append(it)
	_apply(it)

func _apply(it: Dictionary) -> void:
	var p: Vector3 = it.pivot
	var a: float = _pose if _pose != INF else float(it.ang)
	var tr := Transform3D(Basis(Vector3.UP, a), p) * Transform3D(Basis(), -p)
	(it.top as MeshInstance3D).transform = (it.base as Transform3D) * tr

func _process(dt: float) -> void:
	if items.is_empty(): return
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.5
		var pl: Node3D = Game.player
		awake = false
		if pl and is_instance_valid(pl):
			for it in items:
				if (it.at as Vector3).distance_to(pl.global_position) < WAKE: awake = true
	if not awake or _pose != INF: return
	for it in items:
		if not is_instance_valid(it.top): continue
		if it.hold > 0.0:
			it.hold -= dt
			if it.hold <= 0.0: _next(it)
			continue
		it.t = minf(float(it.t) + dt, float(it.dur))
		var k: float = smoothstep(0.0, 1.0, float(it.t) / float(it.dur))
		it.ang = lerpf(float(it.from), float(it.to), k)
		_apply(it)
		if it.t >= it.dur:
			it.hold = _rng.randf_range(5.0, 11.0)   # the operator works the load, then turns again

## pick the next heading: a real swing (at least ~20 deg), never past amp either side of where the crane was built
func _next(it: Dictionary) -> void:
	var amp: float = it.amp
	var to := _rng.randf_range(-amp, amp)
	if absf(to - float(it.ang)) < 0.35: to = clampf(float(it.ang) + (0.5 if float(it.ang) < 0.0 else -0.5), -amp, amp)
	it.from = it.ang; it.to = to; it.t = 0.0
	# eased: the average speed is about 2/3 of the peak
	it.dur = maxf(absf(to - float(it.from)) / (SLEW_SPEED * 0.67), 2.0)
	var pl: Node3D = Game.player
	if pl and (it.at as Vector3).distance_to(pl.global_position) < 50.0:
		Anim.Snd3.at(self, "docks_crane_whir", it.at, -10.0, 60.0)
