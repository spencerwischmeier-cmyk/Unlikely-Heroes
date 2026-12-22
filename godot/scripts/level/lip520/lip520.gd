extends RefCounted
## lip520 (`--no-lip520` leaves it out; PC only): the amber floor lights round the Crane Bot's arena were plain glowing
## bricks. Each is now a raised, rounded glass strip on a steel tray bolted to the floor, in the same space, with the
## same light and pulse. The green weak-spot plate on its cab gets rounded edges, and the counterweight's striped ring on
## the floor is round (it had 40 corners).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lip520") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _lamp: Array[ArrayMesh] = []      # tray and bolts, no glass

## Puts the lamp on `lip`; `glass` keeps pulsing as cranebot.gd sets it.
static func lamps(lip: MultiMeshInstance3D, glass: StandardMaterial3D) -> void:
	if not ON: return
	if _lamp.is_empty():
		var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.2, 0.21, 0.25); steel.metallic = 0.5; steel.roughness = 0.5
		preload("res://scripts/level/metal507/metal507.gd").wear(steel, 1.6)
		var bright := StandardMaterial3D.new(); bright.albedo_color = Color(0.62, 0.65, 0.7); bright.metallic = 0.9; bright.roughness = 0.35
		var m := ArrayMesh.new()
		var tray := _tool()
		_put(tray, D505.box(Vector3(1.8, 0.05, 0.36)), Vector3(0, -0.028, 0))
		for x in [-1.0, 1.0]: _put(tray, D505.box(Vector3(0.09, 0.09, 0.27)), Vector3(x * 0.85, 0.0, 0))
		for x in [-0.27, 0.27]: _put(tray, D505.box(Vector3(0.03, 0.085, 0.27)), Vector3(x, 0.006, 0))      # guard hoops
		tray.commit(m); m.surface_set_material(0, steel)
		var bolts := _tool()
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: _put(bolts, K511.tube(0.02, 0.02, 0.02), Vector3(x * 0.85, 0.05, z * 0.08))
		bolts.commit(m); m.surface_set_material(1, bright)
		_lamp = [m]
	var all: ArrayMesh = _lamp[0].duplicate()
	var strip := _tool(); _put(strip, D505.box(Vector3(1.64, 0.075, 0.24)), Vector3(0, 0.008, 0)); strip.commit(all)
	all.surface_set_material(2, glass)
	lip.multimesh.mesh = all; lip.material_override = null

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at: Vector3) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))
