extends Node
## ground321 (H122, 2026-12-12): follow-on from ground316 (props that float or sink).
##  1. The "reactive props 6 cm into the floor" finding was really the junkyard's stain layer (look68: oil, rust, dust,
##     cracks, puddles; flat translucent planes): look68 lays them 5.8-7 cm above the floor, so they hover over the
##     concrete and cut across anything standing on them, the react44/react73 cans, crates and bottles included. Here
##     every such flat that hovers 4.5-8.5 cm over the floor under it is brought down to 6-25 mm (keeping the order of
##     stacked layers: blot, sheen, speck). The react props then stand on top of their stain and their home spots,
##     rest274's knock-and-return and the react tests are unchanged (nothing about the props moves).
##  2. Two react44 knock props were drawn off their own floor: the scrap plate (half 0.06 for a 5 cm mesh: 3.5 cm in
##     the air, at home and after every knock) and the bottle (2 cm). half() gives the right value; home, settle height
##     and rest274's return all derive from it.
##  3. ground316's clutter set-down also runs on phones (one-time rays at load; the batcher's watch record is updated).
##  4. From the rest of ground316's float/sink list (see /mnt/project-files/manager/ground321/report.md): the kit
##     barrel mesh starts 2.5 cm over its origin, so every kit barrel hovered: kit.gd draws it 2.5 cm lower, and ground316
##     sets the panic clutter's kit barrels down too. (The market barrels' 22 cm "sink" is their wire handle hanging
##     below the deck: left.)
## `--no-ground321` leaves all three out. `--ground321-log` prints counts.
const LOW := 0.045
const HIGH := 0.085
const HALF := { "scrap": 0.025, "bottle": 0.10 }
var L: Node3D
var _frames := 0
var log_on := OS.get_cmdline_user_args().has("--ground321-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-ground321")

## react44_props: the half height a knock prop is set up from its floor with
static func half(sub: String, h: float) -> float:
	return HALF.get(sub, h) if on() else h

static func build(L) -> void:
	var n := new(); n.name = "Ground321"; L.add_child(n)

func _ready() -> void:
	L = get_parent()

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 1: return
	set_physics_process(false)
	var space := L.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collide_with_areas = false
	var moved := 0; var seen := 0
	for mi in L.find_children("L68_*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		if mm == null or not (mm.mesh is PlaneMesh): continue
		var xfs: Array = mi.get_meta("xforms", [])
		if xfs.size() != mm.instance_count: continue
		var g: Transform3D = (mi as Node3D).global_transform
		for i in xfs.size():
			var xf: Transform3D = xfs[i]
			var w := g * xf
			if w.basis.y.normalized().y < 0.98: continue
			seen += 1
			q.from = w.origin + Vector3(0, 0.3, 0); q.to = w.origin - Vector3(0, 0.3, 0)
			var h := space.intersect_ray(q)
			if h.is_empty() or (h.normal as Vector3).y < 0.9: continue
			var gap: float = w.origin.y - (h.position as Vector3).y
			if gap < LOW or gap > HIGH: continue
			var want := 0.006 + (maxf(gap, 0.048) - 0.048) * 0.5
			xf.origin += g.basis.inverse() * Vector3(0, want - gap, 0)
			xfs[i] = xf; mm.set_instance_transform(i, xf)
			moved += 1
		Ground316.sync_batcher(mi)
	if log_on: print("[ground321] stain flats: %d seen, %d brought down to the floor" % [seen, moved])
	preload("res://scripts/level/misc493/zf493.gd").lift(L)   # zf493: then 4 mm up off the floor (near-tier z-fight on compat)

const Ground316 := preload("res://scripts/level/ground316/ground316.gd")
