extends RefCounted
## i919 (`--no-i919` = off, PC only): no stain without the thing it lies on (look46, look64, look68: the painted wear on floors and walls).
##  - walls, look64 (plaza, docks): its rust streaks and dark wall feet are flat cards on the walls' colliders, as the junkyard's were before
##    g752. Where the drawn wall lies further back they hung in the air. They go to g752's decals too, which land on what is drawn;
##  - floors: a stain near an edge stuck out over it by up to a third. It slides back until there is floor under all of it, gets smaller if
##    that isn't enough, and is left out if nothing helps;
##  - STRAY: three stains lay on the invisible blocks of the market's houses, 1 m over the roof and the step that are drawn.
## Same stains, sizes and colours otherwise; no random draws, so no other dressing moves. Puddles and light pools are not touched.
const Device := preload("res://scripts/device.gd")
const G752 := preload("res://scripts/level/g752/g752.gd")
const G1077 := preload("res://scripts/level/g1077/g1077.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i919")
static var LOG: bool = OS.get_cmdline_user_args().has("--i919-log")
const KINDS := ["blot", "decal_blot", "decal_slab", "decal_crack", "decal_speck"]
const STRAY := [Vector3(-69.6, 7.25, 21.2), Vector3(-76.6, 10.35, 21.2), Vector3(-69.6, 1.14, 24.53)]
const RIM := 0.42          # where a stain's edge is looked at (0.5 = the card's own edge, where nothing is painted)
const REACH := 1.2         # how far one may slide, in metres
const SMALL := [1.0, 0.75, 0.55]
static var stats := { seen = 0, moved = 0, smaller = 0, out = 0 }

static func on() -> bool: return ON and Device.tier() == "pc"

## look64's wall stains: true = g752 draws them
static func walls(kind: String, d: Dictionary) -> bool:
	return on() and G752.paints() and d.mesh is QuadMesh and G752.take(kind, d.mat, d.mesh, d.xf, d.col)

## one batch of floor stains (`d.xf` with `d.col`), before it is built. `ray` = the look's own _ray
static func floors(kind: String, d: Dictionary, ray: Callable) -> void:
	if not on() or not (KINDS.has(kind) or kind == "decal_slab810" and G1077.ON) or d.mesh is QuadMesh: return      # g1077: g810's patches too
	var xf := []; var col := []
	for i in d.xf.size():
		stats.seen += 1
		var t = _settle(d.xf[i], ray)
		if t == null: stats.out += 1
		else: xf.append(t); col.append(d.col[i])
		if LOG and (t == null or t != d.xf[i]): print("[i919] %s %s -> %s" % [kind, d.xf[i].origin, "out" if t == null else "%s x%.2f" % [t.origin, t.basis.x.length() / d.xf[i].basis.x.length()]])
	d.xf = xf; d.col = col

static func _settle(xf: Transform3D, ray: Callable):
	for s: Vector3 in STRAY: if s.distance_to(xf.origin) < 0.3: return null
	var pull := _pull(xf, ray)
	if pull == Vector3.ZERO: return xf
	for k: float in SMALL:
		var t := Transform3D(Basis(xf.basis.x * k, xf.basis.y, xf.basis.z * k), xf.origin)
		var gone := 0.0
		while true:
			pull = _pull(t, ray)
			if pull == Vector3.ZERO:
				if gone > 0.0: stats.moved += 1
				if k < 1.0: stats.smaller += 1
				return t
			if gone >= REACH or pull.length() < 0.01: break      # as far as it goes, or floor missing on both sides
			t.origin += pull.normalized() * 0.15; gone += 0.15
	return null

## ZERO = floor under all of it; else the way towards the side that has floor (tiny when there is no such side)
static func _pull(t: Transform3D, ray: Callable) -> Vector3:
	var sum := Vector3.ZERO; var miss := 0
	for i in 8:
		var o := t.basis * Vector3(cos(i * TAU / 8.0) * RIM, 0, sin(i * TAU / 8.0) * RIM)
		var p := t.origin + o
		if (ray.call(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.25, 0)) as Dictionary).is_empty(): miss += 1; sum -= o
	if miss == 0: return Vector3.ZERO
	return sum if sum.length() > 0.01 else Vector3(0.001, 0, 0)

static func report() -> void:
	if LOG: print("[i919] ", stats)
