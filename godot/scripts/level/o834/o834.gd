extends RefCounted
## o834 (`--no-o834` = off; PC only): the heaviest single meshes of the level get lighter versions for far away.
##   window boxes  the leaf balls over the plaza's shops (109,512 + 54,756 corners) were merged per material, which lost the balls' own
##                 lighter versions, so all 39 were drawn in full from everywhere and in every shadow. They are now merged per CELL m,
##                 each ball with its own versions (g642's steps).
##   code shapes   Depot 7's framed towers and ladders (dock545), the climbing blocks (step560), the garden plots' boxes and trim (plot532)
##                 get lod511's versions: the engine's simplifier, under a pixel off, at most a twentieth of the surface lost.
## The near version, the places, the materials and the colliders stay as they were. Report: /mnt/project-files/manager/o834/report.md
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const L611 := preload("res://scripts/level/leaf611/leaf611.gd")
const CELL := 6.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o834") and preload("res://scripts/device.gd").tier() == "pc"

## a finished mesh made in code: handed over once, however often it is used
static func far(m: Mesh) -> Mesh:
	if not ON or not m is ArrayMesh or m.has_meta(&"o834"): return m
	m.set_meta(&"o834", true)
	return L511.far(m)

## plaza.gd _merge_static: true = `mi` is a leaf ball and goes into `balls` ([material, square] -> [[mesh, place], ...]) instead
static func take(mi: MeshInstance3D, m: Material, place: Transform3D, balls: Dictionary) -> bool:
	if not ON or not L611.ON or not mi.mesh.has_meta("leaf611"): return false
	var key := "%d_%d_%d" % [m.get_instance_id(), floori(place.origin.x / CELL), floori(place.origin.z / CELL)]
	if not balls.has(key): balls[key] = { mat = m, parts = [], from = [], shadow = false }
	balls[key].parts.append([mi.mesh, place]); balls[key].from.append(mi)
	if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: balls[key].shadow = true
	return true

static func put(L: Node3D, balls: Dictionary) -> void:
	for b: Dictionary in balls.values():
		var am := ArrayMesh.new(); L611.join(am, b.parts, b.mat, true)
		var out := MeshInstance3D.new(); out.name = "PlazaLeaves"; out.mesh = am; out.material_override = b.mat; out.set_meta(&"o834", true)
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if b.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.add_child(out)
		for mi: MeshInstance3D in b.from: mi.set_meta(&"drawn_in", out.get_instance_id())
