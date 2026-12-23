extends Node
## g646 (`--no-g646` = off, PC only): the puddles mirror what stands round them.
## The renderer's own screen-space reflections skip see-through materials, and wet502's puddles are see-through: beside a crate, a
## container or a wall they still showed bright open sky. From close by, a twin of each puddle (puddle646.gdshader) follows
## the mirrored ray through the depth picture and shows what it meets; where it meets nothing the sky stays.
## Reading the picture makes the renderer copy it (screen508), so the twins exist only within NEAR metres: there they fade in over
## 4 m while wet502's own puddle fades out. No nodes: the twins are drawn straight through the RenderingServer, so nothing that walks
## the level sees them. The player's "Reflections" setting turns the mirror off too.
const NEAR := 17.0
const LIP := 0.2                        # the water's edge: a white outline before, now a faint one
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g646")
const SHADER := preload("res://shaders/puddle646.gdshader")
var rids: Array[RID] = []
var meshes: Array[Mesh] = []           # keeps the drawn meshes alive
var mats := {}                          # wet502's material (its id) -> the twin's
var fars := {}                          # and wet502's own
var _t := 1.0
var _mirror := 1.0

## the two puddle looks, for warm500: drawn once behind the title, so the first puddle met in play costs nothing
static func looks() -> Array:
	if not ON: return []
	var out: Array = []
	for sh in [SHADER, preload("res://shaders/puddle502.gdshader")]:
		var m := ShaderMaterial.new(); m.shader = sh; out.append(m)
	return out

## one twin for a puddle wet502 has just dressed. `far` is wet502's material for it
func add(mesh: Mesh, xf: Transform3D, far: ShaderMaterial) -> void:
	if mesh == null: return
	var key := far.get_instance_id()
	if not mats.has(key):
		var m := ShaderMaterial.new(); m.shader = SHADER; m.render_priority = far.render_priority
		for p in ["half_size", "edge", "tint", "body", "film", "damp654", "film1033"]:
			var v = far.get_shader_parameter(p)
			if v != null: m.set_shader_parameter(p, v)
		m.set_shader_parameter("near_out", NEAR); m.set_shader_parameter("lip_k", LIP)
		mats[key] = m
	fars[key] = far
	far.set_shader_parameter("near_out", NEAR); far.set_shader_parameter("lip_k", LIP)
	var r := RenderingServer.instance_create2(mesh.get_rid(), get_viewport().find_world_3d().scenario)
	RenderingServer.instance_set_transform(r, xf)
	RenderingServer.instance_geometry_set_material_override(r, (mats[key] as ShaderMaterial).get_rid())
	RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	# (measured to the middle of the piece: the biggest is about 3 m across)
	RenderingServer.instance_geometry_set_visibility_range(r, 0.0, NEAR + 2.0, 0.0, 0.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
	preload("res://scripts/level/g993/g993.gd").twin(r)
	rids.append(r); meshes.append(mesh)

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	var on := 1.0 if preload("res://scripts/pc_settings.gd").ssr_allowed else 0.0
	if on == _mirror: return
	_mirror = on
	for m: ShaderMaterial in mats.values(): m.set_shader_parameter("mirror", on)

## dev stills: on = as in the game, off = wet502's puddles alone
func show_twins(on: bool) -> void:
	for r in rids: RenderingServer.instance_set_visible(r, on)
	for k in fars:
		fars[k].set_shader_parameter("near_out", NEAR if on else 0.0); fars[k].set_shader_parameter("lip_k", LIP if on else 1.0)

func _exit_tree() -> void:
	for r in rids: RenderingServer.free_rid(r)
	rids.clear()
