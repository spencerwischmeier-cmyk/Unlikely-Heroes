extends Node
## wet502 (`--no-wet502` = off, PC only): the level's flat puddles and oil patches look like water.
## Before, three different fills: react44 / react71's were flat 16-sided discs with a hard rim, look64's (plaza, docks) an opaque
## sky-blue blob, Container Row's ten were never seen: their meshes face
## down, though Vesk splashed in them. None of them let the floor show through or changed with the view angle.
## Now one shader (shaders/puddle502.gdshader) draws all of them: clear and dark from above, sky at a low angle, an uneven rim
## with a damp band. Nothing is moved, added or resized, and only what is DRAWN changes: the pieces keep their own materials,
## which water351, react73 and zfight240 still read. Left alone: the fountain, the garden channels and the pond (water_hd), and
## the junkyard's oily puddles (soft stains already, in one batch with the plain oil stains).
const Device := preload("res://scripts/device.gd")
const W := preload("res://scripts/level/water351/water351.gd")
const SHADER := preload("res://shaders/puddle502.gdshader")
const G654 := preload("res://scripts/level/g654/g654.gd")
const G646 := preload("res://scripts/level/g646/g646.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-wet502")
static var inst: Node = null
var done := false
var n := {}
var _mats := {}
var _t := 0.0

func _ready() -> void:
	inst = self

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5: return
	_t = 0.0
	if W.ON and (W.inst == null or not W.inst.ready_done): return      # after water351 has set them down
	_apply()
	done = true; set_process(false)

func _mat(kind: String, prio: int) -> ShaderMaterial:
	var k := "%s%d" % [kind, prio]
	if _mats.has(k): return _mats[k]
	var m := ShaderMaterial.new(); m.shader = SHADER; m.render_priority = prio
	match kind:
		"disc": m.set_shader_parameter("edge", 0.95)
		"oil":
			m.set_shader_parameter("edge", 0.95); m.set_shader_parameter("tint", Color(0.03, 0.026, 0.035))
			m.set_shader_parameter("body", 0.86); m.set_shader_parameter("film", 1.0)
		"decal": m.set_shader_parameter("half_size", Vector2(0.5, 0.5)); m.set_shader_parameter("edge", 0.9)
		"decal_oil":      # g654
			m.set_shader_parameter("half_size", Vector2(0.5, 0.5)); m.set_shader_parameter("edge", 0.9)
			m.set_shader_parameter("tint", Color(0.03, 0.026, 0.035)); m.set_shader_parameter("body", 0.86); m.set_shader_parameter("film", 1.0)
		"row": m.set_shader_parameter("half_size", Vector2(1.0, 0.7)); m.set_shader_parameter("edge", 0.95)
	if G654.ON: m.set_shader_parameter("damp654", 1.0)
	if preload("res://scripts/level/g1033/g1033.gd").ON: m.set_shader_parameter("film1033", 1.0)      # g1033: the oil film in finer bands
	_mats[k] = m
	return m

## Container Row's puddle meshes are wound the wrong way round (seen only from under the floor), and star-shaped: a flat piece of
## the size water351 already splashes on is drawn instead
var _pl: PlaneMesh
func _plane() -> PlaneMesh:
	if _pl == null: _pl = PlaneMesh.new(); _pl.size = Vector2(2.0, 1.4)
	return _pl

func _apply() -> void:
	var spots: Array = W.spots if not W.spots.is_empty() else W.collect(Game.level)
	if G654.ON: G654.place(spots)
	var seen := {}
	var near: Node = null
	if G646.ON: near = G646.new(); near.name = "G646"; add_child(near)      # the mirror up close
	for s in spots:
		var gi: GeometryInstance3D = null
		var kind := ""
		match s.src:
			"react":
				if is_instance_valid(s.node) and s.node.get_child_count() > 0: gi = s.node.get_child(0) as GeometryInstance3D
				kind = "oil" if s.kind == "oil" else "disc"
			"look64": gi = s.mi; kind = "decal"
			"row52": gi = s.mi; kind = "row"
		if gi == null: continue
		n[kind] = int(n.get(kind, 0)) + 1
		if near: _twin(near, gi, s, "decal_oil" if kind == "decal" and s.kind == "oil" else kind)
		if seen.has(gi.get_instance_id()): continue
		seen[gi.get_instance_id()] = true
		preload("res://scripts/level/g993/g993.gd").puddle(gi)
		if kind == "row": RenderingServer.multimesh_set_mesh((gi as MultiMeshInstance3D).multimesh.get_rid(), _plane().get_rid())
		var old := gi.material_override
		preload("res://scripts/level/o631/o631_rs.gd").tell(gi, _mat(kind, old.render_priority if old else 0))
		RenderingServer.instance_geometry_set_material_override(gi.get_instance(), _mat(kind, old.render_priority if old else 0).get_rid())
	if G654.ON:
		var g := G654.new(); g.name = "G654"; add_child(g)
		for m: ShaderMaterial in _mats.values(): g.mats.append(m)
		if near: for m: ShaderMaterial in near.mats.values(): g.mats.append(m)
	if near and near.rids.size() > 0 and Array(OS.get_cmdline_user_args()).has("--g646-log"): print("[g646] mirrors: ", near.rids.size())
	if Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--wet502")): print("[wet502] ", n, " in ", seen.size(), " pieces")

## g646: the same piece once more for close by, where it is drawn (a multimesh piece from its own place in it)
func _twin(near: Node, gi: GeometryInstance3D, s: Dictionary, kind: String) -> void:
	var old := gi.material_override
	var far := _mat(kind, old.render_priority if old else 0)
	if gi is MeshInstance3D: near.add((gi as MeshInstance3D).mesh, gi.global_transform, far); return
	var mi := gi as MultiMeshInstance3D
	var xfs: Array = mi.get_meta("xforms", [])
	if mi.multimesh == null or s.idx < 0 or s.idx >= xfs.size(): return
	var xf: Transform3D = xfs[s.idx]
	if xf.basis.x.length() < 0.05: return            # water351 shrank this one away
	near.add(_plane() if kind == "row" else mi.multimesh.mesh, mi.global_transform * xf, far)
