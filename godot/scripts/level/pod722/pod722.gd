extends RefCounted
## pod722 (PC only, `--no-pod722` = off): the cargo pod spilled across the Freight Gangway (stuck495.gd pod()). Every other cargo
## container is drawn with sharp182's clean container (shaped by g633 up close); this one comes through chaos.gd's batches, so
## sharp182's sweep missed it and it kept the stretched old model: flat jagged creases, smeared doors, burnt-out white paint.
## Now it is that same container in a worn cream. Same place and size; its solid box is w_routes' own and stays.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pod722") and preload("res://scripts/device.gd").tier() == "pc"
const TINT := Color(0.7, 0.67, 0.6)       # a shade under depot.gd's cream, which lost its ribs in full sun here
const KEY := "docks/container"             # the pod is the only one of these in chaos.gd's batches

static var _mesh: ArrayMesh

## C = the gangway's chaos.gd node, before the pod goes into its batch
static func skin(C: Node3D) -> void:
	var S = load("res://scripts/level/sharp182/sharp182.gd")
	if not ON or not S.on(): return
	if _mesh == null:
		_mesh = load("res://scripts/level/sharp182/container_mesh.gd").get_mesh().duplicate()      # the shared one has no paint of its own
		var paint := StandardMaterial3D.new(); paint.albedo_color = TINT
		_mesh.surface_set_material(0, S.crisp(paint))
	C._meshes[KEY] = _mesh
