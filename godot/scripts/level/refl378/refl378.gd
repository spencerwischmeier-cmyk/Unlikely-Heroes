extends RefCounted
## refl378: metal and glass reflect the place they're in (PC tier). `--no-refl378` leaves everything as it was.
## Level 1 had no reflection probes, so every metal and glass surface mirrored the open sky (plus SDFGI's coarse
## reflections on PC). Under an open deck that reads fine, but in enclosed sheds and covered bays shiny metal read
## 1.4-1.5x brighter than the place (refl378 bench, GI off; up to 1.5x with GI on). One box-projected probe per enclosed
## patch fixes that: updated once at load, its ambient left alone (only reflections change), shadows off.
## BOXES come from `--refl378-probe=<f> --refl378-cover` (refl378_probe.gd): covered floor on a 3 m grid, a roof 2-8 m
## up and less than 35% of the upper hemisphere open, joined into patches of 27 m2 or more. Re-run it if the layout
## moves. Phones never get them (lite tiers and GL compat), so the phone build is unchanged.
## [centre, size] in world space
const BOXES := [
	[Vector3(127.5, 3.1, 25.5), Vector3(24.0, 6.6, 18.0)],   # 207 m2
	[Vector3(15.0, 2.6, 42.0), Vector3(9.0, 5.5, 9.0)],   # 81 m2
	[Vector3(-72.0, 11.4, -42.0), Vector3(9.0, 5.5, 9.0)],   # 54 m2
	[Vector3(-34.5, 1.8, 90.0), Vector3(18.0, 4.1, 3.0)],   # 54 m2
	[Vector3(-19.5, 2.3, 45.0), Vector3(6.0, 5.1, 3.0)],   # 27 m2
	[Vector3(19.5, 18.2, -46.5), Vector3(6.0, 4.3, 6.0)],   # 27 m2
	[Vector3(96.0, 1.2, 39.0), Vector3(3.0, 2.9, 9.0)],   # 27 m2
	[Vector3(135.0, 2.0, 45.0), Vector3(9.0, 4.5, 3.0)],   # 27 m2
]
## SDFGI already darkens covered places, so a full-strength probe read 1.2-1.3x there: 0.7 while GI is on (bench Q
## 0.96-1.01), 1.0 with GI off (0.83-0.89). The GI setting can change mid-play, so the holder follows it.
const GI_ON := 0.7
const GI_OFF := 1.0
class Holder extends Node3D:
	var _t := 0.0
	var _gi := -1
	func _process(dt: float) -> void:
		_t -= dt
		if _t > 0.0: return
		_t = 0.5
		var w := get_world_3d()
		var e: Environment = w.environment if w else null
		if e == null: return
		var gi := 1 if e.sdfgi_enabled else 0
		if gi == _gi: return
		_gi = gi
		for p in get_children():
			if p is ReflectionProbe: (p as ReflectionProbe).intensity = GI_ON if gi == 1 else GI_OFF

const MARGIN := Vector3(2.0, 0.4, 2.0)     # the box reaches a little past the patch so its edges blend into the sky

static func run(L: Node3D) -> void:
	var holder := Holder.new(); holder.name = "Refl378Probes"; L.add_child(holder)
	holder.global_transform = Transform3D.IDENTITY
	for i in BOXES.size():
		make_probe(holder, BOXES[i][0], BOXES[i][1] + MARGIN, "Refl378_%d" % i)
	if OS.get_cmdline_user_args().has("--refl378-log"): print("[refl378] %d probes placed" % BOXES.size())

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-refl378"): return false
	return RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--refl378-force")

## A box-projected probe filling a covered space: updated once, its ambient left to the place (reflections only).
static func make_probe(parent: Node3D, center: Vector3, size: Vector3, name := "Refl378Probe") -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = name
	p.size = size
	p.box_projection = true
	p.interior = false        # open fronts and windows: the sky outside stays in the capture
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	p.enable_shadows = false
	p.max_distance = maxf(size.x, maxf(size.y, size.z)) * 1.5
	p.position = center
	parent.add_child(p)
	return p

static func bench_probe(parent: Node3D, c: Vector3, kind: String) -> void:
	var p := make_probe(parent, c + Vector3(0, 1.7, 0), Vector3(8.4, 3.4, 8.4) + MARGIN, "Probe_" + kind)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pint="): p.intensity = float(a.substr(7))
