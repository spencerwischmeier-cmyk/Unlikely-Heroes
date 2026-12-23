extends RefCounted
## o631 (PC only, `--no-o631` = off): the looks warm500 still missed are drawn behind the title too. Found with `--warm500-log` on a
## quiet run and a whole story run with every waiting batch joined (manager/o631/report.md). Used by warm500.gd:
##   piece()  looks a later pass makes out of this piece: swim579's copies whose pattern stays on a moving part (plain and with
##            pop222's fade), screen508's far water, cam254's cut-up cloth
##   last()   draw498's three shadow shaders, the gulls, and LIST: looks that only exist once play is on (the Crew Chief's and the
##            Crane Bot's armour, blasts, sparks, aim lines, shadow stand-ins, enemies fading
##            out right at the lens)
##   sharp()  aniso366 sharpens a shader when a new piece brings it in; for the cloth that was 29 s into play, and every cloth piece's
##            shader was built again. Done with the wind text now.
##   and two mistakes in warm500: EXTRA's unlit looks were drawn lit (another shader), and merged pieces with vertex colours were drawn
##   without them (another layout).
## To check: `--warm500-log --warm500-dry`, then manager/warm500/tools/hit.py. New rows go to LIST: "<look> @<layout>" as the log has them.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o631")
const SWIM := preload("res://scripts/systems/swim579.gd")
const ANISO := preload("res://scripts/level/aniso366/aniso366.gd")
const ONCE := preload("res://scripts/level/o618/once618.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const FAR508 := preload("res://scripts/level/screen508/screen508.gd")
const TINTED := "34359742495/3"        # what the batcher makes of pieces with vertex colours: PRIM and a colour
const CUT := "34359738399/3"           # cloth without an index; cam254's pieces of it have one
const LIST := """
std transparency=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat @prim
shader res://shaders/ground.gdshader @34359742471/3
std shading_mode=1 normal_enabled rim_enabled backlight_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @prim
std shading_mode=1 texture_filter=3 texture_repeat @34359738391/3
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat @34359738391/3
std shading_mode=1 normal_enabled rim_enabled backlight_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @prim
std shading_mode=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat distance_fade_mode=2 @34359742479/3
std cull_mode=2 shading_mode=1 texture_filter=5 texture_repeat distance_fade_mode=2 @prim
std shading_mode=1 texture_filter=3 texture_repeat distance_fade_mode=2 @34359738391/3
std shading_mode=1 emission_enabled emission_operator=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @prim
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @34359742465/3
shader res://shaders/aim519.gdshader @prim
std transparency=1 blend_mode=1 cull_mode=2 texture_filter=3 texture_repeat billboard_mode=1 billboard_keep_scale proximity_fade_enabled distance_fade_mode=1 @prim
std transparency=1 blend_mode=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=3 texture_repeat distance_fade_mode=1 @34359742481/3
std transparency=1 blend_mode=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=3 texture_repeat proximity_fade_enabled distance_fade_mode=1 @34359742481/3
std transparency=1 blend_mode=1 cull_mode=2 texture_filter=3 texture_repeat billboard_mode=1 @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled texture_filter=5 texture_repeat metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
std transparency=1 cull_mode=2 texture_filter=3 texture_repeat @prim
std transparency=1 cull_mode=2 texture_filter=3 texture_repeat @34359738375/3
std cull_mode=2 shading_mode=1 normal_enabled texture_filter=5 texture_repeat distance_fade_mode=2 metallic_texture_channel=2 roughness_texture_channel=1 @34359738375/3
std transparency=1 blend_mode=1 cull_mode=2 disable_fog vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale distance_fade_mode=1 @prim
std transparency=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat @34359742479/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled texture_filter=3 texture_repeat metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled texture_filter=3 texture_repeat metallic_texture_channel=2 roughness_texture_channel=1 @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @34896613383/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @34359742471/3
shader res://shaders/spark516_tail.gdshader @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled texture_filter=3 texture_repeat metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
std shading_mode=1 emission_enabled emission_operator=1 texture_filter=5 texture_repeat @prim
std shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled texture_filter=3 texture_repeat distance_fade_mode=2 metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
std shading_mode=1 emission_enabled emission_operator=1 texture_filter=5 texture_repeat distance_fade_mode=2 @prim
std shading_mode=1 emission_enabled normal_enabled uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @prim
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled texture_filter=5 texture_repeat distance_fade_mode=2 metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @34359742471/3
std cull_mode=2 shading_mode=1 emission_enabled normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat distance_fade_mode=2 @34896613383/3
std shading_mode=1 texture_filter=3 texture_repeat @34359767111/3
"""

var _rs = preload("res://scripts/level/o631/o631_rs.gd").new()      # what img495 to img497 set on the RenderingServer
var _seen := {}
var _rods = preload("res://scripts/level/o631/o631_rods.gd").new()      # g630's looks
var _o727 = preload("res://scripts/level/o727/o727.gd").new() if preload("res://scripts/level/o727/o727.gd").ON else null      # what New Game and the cutscenes bring

func sharp(sh: Shader) -> void:
	if ANISO.wanted(): ANISO._patch(sh)

func piece(w, g: GeometryInstance3D, pop: Node) -> void:
	var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
	if me == null: return
	_rods.piece(w, g, me)
	if _o727 != null: _o727.piece(w, g, me)
	for s in me.get_surface_count():
		var m: Material = g.material_override
		if m == null: m = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else me.surface_get_material(s)
		if m == null: continue
		var k := [m.get_instance_id(), me.get_instance_id(), s]
		if _seen.has(k): continue
		_seen[k] = true
		var lay: String = w.layout(me, s)
		var sm := m as ShaderMaterial
		if sm != null and sm.shader != null and lay == CUT and w._swayed.has(sm.shader.get_instance_id()): w._want(m, null, TINTED)
		if not g is MeshInstance3D: continue
		if sm != null and sm.shader != null and sm.shader.code.contains("hint_screen_texture"):
			var far := FAR508.far_code(sm.shader.code)
			if far != "": w._want(_with(sm, ONCE.of(far)), me, lay)
		if not SWIM._by_world(m) or sm == null and not _moves(g): continue
		if sm == null: w._want(SWIM.own(m, Vector3.ONE), me, lay); continue
		w._want(_with(sm, SWIM.shader(sm.shader.code)), me, lay)
		if g.visibility_range_end * w.WIDEN < w.POP.MIN_END or pop == null or not w.POP.SHADERS.has(String(sm.shader.resource_path).get_file()): continue
		var c := pop._copy_shader(sm, 0.0, -1.0, -1.0, 0.0) as ShaderMaterial
		if c != null: w._want(_with(sm, SWIM.shader(c.shader.code)), me, lay)
	_rs.piece(w, g, me)

## (paint shaders are wanted for pieces that seem still too: another script may move them, as the arena bridge's trolley, and it is two looks more)
## a part of a moving body or of something with a script of its own: it may move (a wrong guess costs four frames behind the title)
func _moves(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != Game.level:
		if p is AnimatableBody3D or p.get_script() != null: return true
		p = p.get_parent()
	return false

func last(w) -> void:
	await _rods.last(w)
	for cull in [0, 2, D498.DITHERS]: w._want(_with(null, ONCE.of(D498.text(cull))), null, "34360258769/3" if cull >= D498.DITHERS else "34360258753/3")
	w._want(preload("res://scripts/level/air496/air496.gd")._gull_mesh().surface_get_material(0), null, "34359738383/3")
	_rs.last(w)
	if _o727 != null: _o727.last(w)
	var rows: String = LIST + (_o727.LIST if _o727 != null else "")
	for l: String in rows.split("\n", false):
		var look := l.get_slice(" @", 0); var lay := l.get_slice(" @", 1)
		if _o727 != null: _o727.moved_on(w, look, lay)
		w._want(_with(null, load(look.trim_prefix("shader "))) if look.begins_with("shader ") else w._from_key(look), null, lay)

static func _with(m: ShaderMaterial, sh: Shader) -> ShaderMaterial:
	var c: ShaderMaterial = m.duplicate() if m != null else ShaderMaterial.new()
	c.shader = sh
	return c

static var _boxes := {}
## a box with exactly the vertex layout "<format>/3"
static func box(lay: String) -> ArrayMesh:
	if _boxes.has(lay): return _boxes[lay]
	var f := int(lay.get_slice("/", 0))
	var b := BoxMesh.new().get_mesh_arrays(); var ix: PackedInt32Array = b[Mesh.ARRAY_INDEX]
	var a := []; a.resize(Mesh.ARRAY_MAX)
	var n := (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var full := PackedColorArray(); full.resize(n); full.fill(Color.WHITE)
	var four := PackedFloat32Array(); four.resize(n * 4)
	for i in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		if f & (1 << i): a[i] = full if i == Mesh.ARRAY_COLOR else (b[Mesh.ARRAY_TEX_UV] if i == Mesh.ARRAY_TEX_UV2 else (four if i >= Mesh.ARRAY_CUSTOM0 else b[i]))
	if f & Mesh.ARRAY_FORMAT_CUSTOM0 and (f >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK == Mesh.ARRAY_CUSTOM_RGBA_HALF:
		var half := PackedByteArray(); half.resize(n * 8); a[Mesh.ARRAY_CUSTOM0] = half
	if f & Mesh.ARRAY_FORMAT_INDEX: a[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, f & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (0xfff << Mesh.ARRAY_FORMAT_CUSTOM_BASE)))
	_boxes[lay] = me
	return me
