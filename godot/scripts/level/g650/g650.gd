extends Node
## g650 (PC only, D by default since Spencer picked it 12-22): the big smoke columns (chaos.gd column()) without the hard line at the skyline. The fog
## they are made of darkens buildings and clouds but never the sky (volumetric_fog_sky_affect 0), so each stopped dead there.
##   --g650     D: the same plume drawn as a see-through volume over sky and scenery alike (smoke_plume.gdshader)
##   --g650=b   B: the fog version, gone 9 m above its fire (smoke_column.gdshader fade_m)
##   --no-g650  as before, whatever DEFAULT says
## D keeps the FogVolume in the tree and only takes it off the camera's layers, so smoke383 (wind and gusts), liberation (thins
## a freed area's column) and the movie sets go on steering it; this node copies what they set. The plume itself is a bare
## RenderingServer instance: no scan of the level's meshes can merge, hide or collide with it.
const DEFAULT := "d"                   # Spencer 12-22 5:25 PM ET picked D. "" = off, "d" or "b": what plays without a flag
const FADE_M := 9.0
const FAR := 126.0                     # not drawn beyond (the shader has faded it out by 125 m)
const DENS := 0.2625                   # fog density to the volume's density per metre (1.6 -> 0.42)
static var MODE: String = _mode()

var fv: FogVolume
var _mesh: BoxMesh
var _mat: ShaderMaterial
var _inst: RID
var _t := 1.0
var _shown := false

static func _mode() -> String:
	if preload("res://scripts/device.gd").tier() != "pc": return ""
	var m := DEFAULT
	for a in OS.get_cmdline_user_args():
		if a == "--no-g650": return ""
		if a == "--g650": m = "d"
		elif a.begins_with("--g650="): m = a.get_slice("=", 1)
	return m if m in ["b", "d"] else ""

static func dress(v: FogVolume) -> void:
	if MODE == "b": (v.material as ShaderMaterial).set_shader_parameter("fade_m", FADE_M)
	elif MODE == "d":
		var n: Node = load("res://scripts/level/g650/g650.gd").new()
		n.name = "Plume650"; n.fv = v; v.add_child(n)

func _enter_tree() -> void:
	if _inst.is_valid(): RenderingServer.instance_set_scenario(_inst, fv.get_world_3d().scenario); return
	var src := fv.material as ShaderMaterial
	_mesh = BoxMesh.new(); _mesh.size = fv.size
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/smoke_plume.gdshader")
	_mat.set_shader_parameter("noise_tex", src.get_shader_parameter("noise_tex"))
	_mat.set_shader_parameter("size", fv.size)
	_mesh.material = _mat
	_inst = RenderingServer.instance_create2(_mesh.get_rid(), fv.get_world_3d().scenario)
	RenderingServer.instance_geometry_set_cast_shadows_setting(_inst, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.instance_geometry_set_visibility_range(_inst, 0.0, FAR, 0.0, 0.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
	RenderingServer.instance_set_visible(_inst, false)       # _process shows it when the column is
	fv.layers = 0
	_sync()

func _exit_tree() -> void:
	if _inst.is_valid(): RenderingServer.instance_set_scenario(_inst, RID())

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _inst.is_valid(): RenderingServer.free_rid(_inst)

func _process(dt: float) -> void:
	var on := fv.is_visible_in_tree()
	if on != _shown: _shown = on; RenderingServer.instance_set_visible(_inst, on)
	_t += dt
	if _t < 0.1: return                    # smoke383 moves the lean at 10 Hz
	_t = 0.0
	if on: _sync()

func _sync() -> void:
	var src := fv.material as ShaderMaterial
	RenderingServer.instance_set_transform(_inst, fv.global_transform)
	var d = src.get_shader_parameter("density")
	_mat.set_shader_parameter("density", (1.6 if d == null else float(d)) * DENS)
	_mat.set_shader_parameter("lean", src.get_shader_parameter("lean"))
	var sun: DirectionalLight3D = Game.main.sun if Game.main and "sun" in Game.main else null
	if sun: _mat.set_shader_parameter("sun_dir", sun.global_basis.z)
