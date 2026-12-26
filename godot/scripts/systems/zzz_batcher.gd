extends Node
## Static batching: the level is built from thousands of separate little meshes (boxes, cylinders, props),
## and each one costs the renderer a draw call per pass (colour, depth and up to four shadow cascades).
## Once the level is up, this merges the pieces that never move into one mesh per material, per 32 m
## cell, per shadow/draw-distance setting, and removes the originals. Collision is untouched (it lives
## on separate bodies).
##
## A piece is only merged when nothing can move, hide or restyle it later:
##  - it is a plain MeshInstance3D (no script, no children) with StandardMaterial3D materials only
##    (shader materials may use per-instance values), not transparent, not skinned
##  - neither it nor any parent up to the level has a script, is a moving body (Animatable, Rigid,
##    Character), is a gate/mover/hook/bouncer, or is referenced from any script's variables
##  - it did not move or change visibility while the level was watched for a moment
## `--no-batch` turns it off; `--batch-log` prints what it did.
##
## Phones (`--quality=phone`) also unroll the still MultiMeshes of the look passes (market, routes, docks,
## mast, yard, the chaos clutter) into the same batches: each prop there is a multimesh with one draw per
## material, so twenty props side by side were twenty-odd draws each; merged per material per cell they
## share a handful. Instances that fade on the way out lose the fade (it sends them through the slow
## transparent pass on the compat renderer). PC and desktop browsers keep their multimeshes.
## `--no-phone-trim2` turns this off (with the other phone draw trims, systems/phone_trim.gd).

const CELL := 64.0
const Device := preload("res://scripts/device.gd")
## multimeshes liberation (systems/liberation.gd) edits instance by instance: never unrolled
const MM_SKIP := ["Chaos_suitcase_teal", "Chaos_suitcase_coral", "Chaos_suitcase_mustard", "Chaos_duffel", "Chaos_stall_wreck"]
## phones: chaos clusters only flicker their fire lights and signs; their multimeshes may unroll
const MM_PARENT_OK := ["res://scripts/level/layout/chaos.gd"]
## phones: area life nodes whose scripts only move the nodes they hold (those stay out, see refs); the
## still dressing parented under them merges like any other
const LIFE_OK := ["res://scripts/level/docks/anim.gd", "res://scripts/level/gardens/garden_life.gd", "res://scripts/level/terrace/terrace_life.gd",
	"res://scripts/level/docks/docks_look.gd", "res://scripts/level/mast/mast_look.gd", "res://scripts/level/yard/yard_look.gd"]
func _life_ok(c: Node) -> bool:
	return c is Node3D and not (c is CollisionObject3D) and LIFE_OK.has(String(c.get_script().resource_path))
const MM_MAX_INST := 400
## `--no-perf67`: kitbash pieces stay separate on phones
var no_perf67 := OS.get_cmdline_user_args().has("--no-perf67")
const MAX_VERTS := 65535         # vertices in one batch (split above that)
## web: half that, so the one batch being built at a time (its arrays, the mesh made from them and the
## renderer's copy) takes half the room on top of the heap (~1,260 batches instead of ~1,210)
const WEB_MAX_VERTS := 32768
## mem89: a multimesh bigger than this stays a multimesh on phones (unrolled it is its mesh x its instances in new vertex
## data, and being one draw per material already it gained nothing from merging); `--no-mem89` keeps the 150k cap
const MM_MAX_VERTS_M89 := 20000
## mem104: phones keep a multimesh above this many unrolled vertices as a multimesh (unrolled, each copy of its mesh is stored again)
const MM_MAX_VERTS_M104 := 3000
var no_mem89 := OS.get_cmdline_user_args().has("--no-mem89")
var no_mem104 := OS.get_cmdline_user_args().has("--no-mem104")
const MM_MAX_VERTS := 150000     # instances x vertices of one multimesh
var mm_budget := 2500000         # vertices unrolled in all (phone memory)
var unroll := false
const D309 := preload("res://scripts/level/draw309/draw309.gd")
var pc309: bool = D309.pc_merge()
var mm_verts := 0
const WATCH_T := 1.2
const SLICE_US := 4000
var done := false

var log_on := false
var refs := {}
var cands: Array = []           # [MeshInstance3D, Transform3D, visible]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-batch") or Game.level == null: done = true; return
	log_on = args.has("--batch-log")
	unroll = Device.phone() and not args.has("--no-phone-trim2") and not args.has("--no-batch-mm")
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var t0 := Time.get_ticks_msec()
	var referenced := _referenced_nodes()
	refs = referenced
	if log_on: preload("res://scripts/level/o628/o628_census.gd").holders(referenced)   # o628: whose variables keep the most pieces out
	_collect(Game.level, referenced, false)
	if unroll: _collect_mm()
	if log_on: print("[batch] %d candidates (%d referenced nodes excluded) in %d ms" % [cands.size(), referenced.size(), Time.get_ticks_msec() - t0])
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, WATCH_T, true): return
	var c254: Node = Game.level.get_node_or_null("Cam254") if is_instance_valid(Game.level) else null   # cam254: wait for its time-sliced pass, leave its pieces out
	while c254 != null and is_instance_valid(c254) and not c254.done:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	cands = cands.filter(func(c): return not is_instance_valid(c[0]) or not (c[0] as Object).has_meta("cam254"))
	await preload("res://scripts/level/step560/step560.gd").run(Game.level, self)   # step560: bare climbing blocks get a body (PC)
	await preload("res://scripts/level/round512/round512.gd").run(Game.level, self)   # round512: round things get enough sides (PC), a slice a frame
	if not is_inside_tree() or not is_instance_valid(Game.level): return
	await _merge()
	if not is_inside_tree(): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if args.has("--batch-why"): _why()

## debug: why the meshes that are still separate weren't merged, by area
func _why() -> void:
	var out := {}
	for mi in Game.level.find_children("*", "MeshInstance3D", true, false):
		if mi.get_parent().name == "StaticBatches" or not mi.is_visible_in_tree(): continue
		var r := "?"
		if mi.get_script() != null: r = "script"
		elif mi.mesh == null: continue
		elif mi.get_child_count() > 0: r = "children"
		elif not _mergeable(mi):
			var m = mi.get_active_material(0)
			r = "material %s on %s" % [m.get_class() if m else "none", mi.mesh.get_class() if mi.mesh else "no mesh"]
			if m is StandardMaterial3D and mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES: r = "not triangles"
			elif mi.mesh and mi.mesh.get_surface_count() > 1: r += " (multi-surface)"
			if m is ShaderMaterial: r = "shader " + ((m as ShaderMaterial).shader.resource_path.get_file() if (m as ShaderMaterial).shader else "?")
			elif m is StandardMaterial3D and m.transparency != 0: r = "transparent"
		else:
			var a: Node = mi.get_parent()
			while a != Game.level and a != null:
				if a.get_script() != null and not ((unroll or pc309) and _life_ok(a)): r = "scripted parent " + String(a.name); break
				a = a.get_parent()
			if r == "?":
				a = mi
				while a != Game.level and a != null:
					if refs.has(a): r = "referenced " + a.get_class() + " by " + str(refs[a]); break
					if a.get_meta_list().size() > 0: r = "meta " + ",".join(a.get_meta_list()) + (" (self)" if a == mi else ""); break
					var nm := String(a.name).to_lower()
					for k in SKIP_NAMES: if nm.contains(k): r = "name " + k; break
					if r != "?": break
					if a is CollisionObject3D: r = "body " + a.get_class(); break
					a = a.get_parent()
			if r == "?": r = "single in group"
		var path := str(mi.get_path()).split("/")
		var k := (path[4] if path.size() > 5 else "-") + " : " + r
		out[k] = int(out.get(k, 0)) + 1
	var ks := out.keys(); ks.sort_custom(func(a, b): return out[a] > out[b])
	for k in ks.slice(0, 40): print("[why] %5d  %s" % [out[k], k])

## Every node held in some script's variables (directly, or inside arrays and dictionaries).
var _no628 := OS.get_cmdline_user_args().has("--no-o628")
func _referenced_nodes() -> Dictionary:
	var out := {}
	var R410 := preload("res://scripts/level/reload410/reload410.gd"); R410.scan_begin()   # reload410: counted, root test / log nodes left out, capped
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if R410.skip_root_child(n): continue
		stack.append_array(n.get_children())
		var sc: Script = n.get_script()
		if sc == null or n == self: continue
		if n.is_in_group(&"only_reads") and not _no628: continue      # o628: it looks at other nodes' meshes and never moves, hides or restyles them
		for prop in n.get_property_list():
			if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			_scan_value(n.get(prop.name), out, 0, String(sc.resource_path).get_file() + "." + String(prop.name))
	R410.scan_end(out.size())
	return out

## perf67: variables a script only reads from (position for a sound, a one-off look): their nodes' still children batch.
## property -> dictionary keys that stay held (the rest of such an entry is read only); [] = nothing in it moves
const READ_ONLY_HOLD := { "yard_life.gd.speakers": [], "yard_life.gd.pen_cages": ["door", "lock", "collider"] }

func _scan_value(v, out: Dictionary, depth: int, who := "") -> void:
	if not preload("res://scripts/level/reload410/reload410.gd").visit(): return   # reload410: counted, capped
	if depth > 4 or (READ_ONLY_HOLD.get(who, null) == [] and not no_perf67): return
	if typeof(v) == TYPE_OBJECT:
		if is_instance_valid(v) and (v is Node or v is Material): out[v] = who
	elif v is Array:
		for x in v: _scan_value(x, out, depth + 1, who)
	elif v is Dictionary:
		var keep = READ_ONLY_HOLD.get(who, null)
		for k in preload("res://scripts/level/save397/save397.gd").keys_of(v):   # save397: a plain key list (freed-object keys looped for ever)
			if keep != null and not no_perf67 and not (keep as Array).has(String(k)): continue
			_scan_value(v.get(k), out, depth + 1, who); _scan_value(k, out, depth + 1, who)

const SKIP_NAMES := ["skyworld", "chaos", "panic", "crowd", "porch_chair", "arenabridge", "door", "gate",
	"bridge", "rotor", "blade", "turbine", "dish", "lift", "fan", "flag", "beacon", "vesk", "dodger"]

func _collect(n: Node, referenced: Dictionary, _unused: bool) -> void:
	for c in n.get_children():
		if referenced.has(c) or not _meta_ok(c): continue
		if c.get_script() != null and not ((unroll or pc309) and _life_ok(c)): continue   # draw309: PC too
		if c is AnimatableBody3D or c is RigidBody3D or c is CharacterBody3D or c is Skeleton3D: continue
		if c is CanvasItem or c is AnimationMixer or c is GPUParticles3D or c is CPUParticles3D: continue
		var nm := String(c.name).to_lower()
		var skip := false
		for k in SKIP_NAMES: if nm.contains(k): skip = true; break
		if skip: continue
		if c is Node3D and not (c as Node3D).visible: continue
		if c is MeshInstance3D and _mergeable(c as MeshInstance3D) and not (pc309 and not unroll and D309.keep(c, _unused or D309.shader_piece(c))): cands.append([c, (c as Node3D).global_transform, 0])
		if c.get_child_count() > 0: _collect(c, referenced, _unused or (pc309 and not unroll and c.get_script() != null))   # draw309: (under a life node)

## no notes, or (phones) only the box size the web build stores as a note in place of the shader value
func _meta_ok(n: Node) -> bool:
	var ml := n.get_meta_list()
	if ml.is_empty(): return true
	return unroll and ml.size() == 1 and ml[0] == &"box_half"

## mem104 (phone heap): a detailed piece (a surface of over 1,500 vertices) gains next to nothing from merging (one draw is one draw) but
## merging stores its vertices again for every copy of the mesh in the level; on the phone build ~100 such pieces were 1.5M of the
## 3.3M merged vertices. They stay separate pieces and keep sharing their one mesh. `--no-mem104` merges them as before.
const BIG_SURFACE := 1500
func _big(m: Mesh) -> bool:
	if not unroll or no_mem104 or not (m is ArrayMesh): return false
	for s in m.get_surface_count():
		if (m as ArrayMesh).surface_get_array_len(s) > BIG_SURFACE: return true
	return false

func _mergeable(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or not mi.visible or mi.skin != null: return false
	if _big(mi.mesh) or mi.has_meta(&"o834"): return false      # o834: joined already, with lighter versions a merge would lose
	if not (mi.mesh is ArrayMesh or mi.mesh is PrimitiveMesh): return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0: return false
	if mi.material_overlay != null or mi.visibility_range_begin > 0.0: return false
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if (unroll or pc309) and _world_shader(m):   # draw309: PC too
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return false
			continue
		if not (m is StandardMaterial3D): return false
		var sm := m as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: return false
		if sm.next_pass != null: return false
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return false
	return true

## Phones: shaders that work from world position and normal only (worn_surface; painted_steel as the
## compat renderer loads it, with its per-piece box size a constant 0, see level/compat_slots.gd) give the
## same picture once their pieces are merged, so those merge like plain ones (per shared material).
func _world_shader(m: Material) -> bool:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).next_pass != null: return false
	var sm := m as ShaderMaterial
	if sm.shader == null: return false
	if not _shader_kind.has(sm.shader): _shader_kind[sm.shader] = _kind_of(sm.shader.code)
	match int(_shader_kind[sm.shader]):
		1: return true
		3: return not no_perf67
		2:
			var bh = sm.get_shader_parameter("box_half")
			if bh is Vector3 and bh != Vector3.ZERO: return false
			var uh = sm.get_shader_parameter("unit_half")
			return uh == null or float(uh) == 0.0
	return false
var _shader_kind := {}

## 1: world position and normal only (worn_surface); 2: painted_steel with its box size constant (here,
## compat_slots.gd) or a plain uniform left at 0 (the web build: web/patch_project.py turns instance
## uniforms into uniforms and their setters into metas); 0: anything else
func _kind_of(c: String) -> int:
	if c.contains("instance uniform") or c.contains("blend_add"): return 0
	# perf67: kitbash.gdshader: per-vertex object-space data (UV, UV2, CUSTOM0/1) baked into the meshes, carried through the merge
	if c.begins_with("//KITBASH_BATCH") and _count(c, "MODEL_MATRIX") == 2: return 3
	var rx := RegEx.create_from_string("\\b(UV|UV2|COLOR|ALPHA|INSTANCE_ID|INSTANCE_CUSTOM|NODE_POSITION_WORLD|NODE_POSITION_VIEW)\\b|\\bVERTEX\\s*[+\\-*/]?=(?!=)")
	if c.count("MODEL_MATRIX") == 2 and c.contains("wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;") \
		and c.contains("wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);") and rx.search(c) == null \
		and _count(c, "VERTEX") == 1 and _count(c, "NORMAL") == 1: return 1
	# (garden_surface also reads its object-space position for the wood grain: it stays)
	if (c.contains("const vec3 box_half = vec3(0.0);") or c.contains("uniform vec3 box_half = vec3(0.0);")) \
		and not c.contains("ALPHA") and not c.contains("INSTANCE_") and not c.contains("NODE_") and not c.contains("= lpos"): return 2
	return 0

## whole-word uses of an identifier (object-space VERTEX/NORMAL reads beyond the world-position lines)
func _count(c: String, w: String) -> int:
	return RegEx.create_from_string("\\b" + w + "\\b").search_all(c).size()

## Phones: still multimeshes (see the top). Same rules as single pieces, except that a chaos.gd parent is
## fine and the build-time notes "xfs" (chaos.gd) and "xforms" (tkit.gd, read by the ground pass) are too.
## `--batch-why` prints why each multimesh stayed.
func _collect_mm() -> void:
	var n_mm := 0
	for n in Game.level.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if not _mm_ok(mmi):
			if why_mm: print("[why-mm] %s  %s" % [_mm_reason, str(mmi.get_path()).trim_prefix("/root/Main/Level/")])
			continue
		var mm := mmi.multimesh
		var v := 0
		for s in mm.mesh.get_surface_count():
			v += (mm.mesh as ArrayMesh).surface_get_array_len(s) if mm.mesh is ArrayMesh else (_arrays(mm.mesh, s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		v *= mm.instance_count
		if v > (MM_MAX_VERTS if no_mem89 else (MM_MAX_VERTS_M89 if no_mem104 else MM_MAX_VERTS_M104)) or mm_verts + v > mm_budget:
			if why_mm: print("[why-mm] verts %d  %s" % [v, str(mmi.get_path()).trim_prefix("/root/Main/Level/")])
			continue
		if log_on and args_hist: print("[mm-hist] %d verts (%d inst) %s" % [v, mm.instance_count, str(mmi.get_path()).trim_prefix("/root/Main/Level/")])
		mm_verts += v; n_mm += 1
		cands.append([mmi, mmi.global_transform, mm.instance_count, mm.get_instance_transform(0)])
	if log_on: print("[batch] phone: %d multimeshes to unroll, %d vertices" % [n_mm, mm_verts])

var args_hist := OS.get_cmdline_user_args().has("--mm-hist")
var why_mm := OS.get_cmdline_user_args().has("--batch-why")
var _mm_reason := ""
func _mm_ok(mmi: MultiMeshInstance3D) -> bool:
	if MM_SKIP.has(String(mmi.name)) or refs.has(mmi) or mmi.get_script() != null or not mmi.is_visible_in_tree(): return _no("skip/ref/script/hidden")
	for mk in mmi.get_meta_list(): if mk != "xfs" and mk != "xforms": return _no("meta " + mk)
	var mm := mmi.multimesh
	if mm == null or refs.has(mm) or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D: return _no("format")
	if mm.visible_instance_count >= 0 or mm.instance_count < 1: return _no("visible count")
	if mm.instance_count > MM_MAX_INST: return _no("instances %d" % mm.instance_count)
	if not (mm.mesh is ArrayMesh or mm.mesh is PrimitiveMesh): return _no("mesh type")
	if mm.mesh is ArrayMesh and (mm.mesh as ArrayMesh).get_blend_shape_count() > 0: return _no("blend shapes")
	if _big(mm.mesh): return _no("big mesh")
	if mmi.material_overlay != null or mmi.visibility_range_begin > 0.0 or mmi.get_child_count() > 0: return _no("overlay/range begin/children")
	for s in mm.mesh.get_surface_count():
		var m := _mm_mat(mmi, s)
		if _world_shader(m): continue
		if not (m is StandardMaterial3D): return _no("not standard material " + (((m as ShaderMaterial).shader.resource_path.get_file() if (m as ShaderMaterial).shader else "?") if m is ShaderMaterial else m.get_class() if m else "none"))
		var sm := m as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or sm.next_pass != null: return _no("transparent")
		if mm.mesh is ArrayMesh and (mm.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return _no("not triangles")
	var nm := String(mmi.name).to_lower()
	for k in SKIP_NAMES: if k != "chaos" and nm.contains(k): return _no("name")
	var a: Node = mmi.get_parent()
	while a != null and a != Game.level:
		if refs.has(a) or a.get_meta_list().size() > 0: return _no("parent referenced/meta")
		if a is AnimatableBody3D or a is RigidBody3D or a is CharacterBody3D or a is Skeleton3D: return _no("moving parent")
		if a is Node3D and not (a as Node3D).visible: return _no("hidden parent")
		var chaos := a.get_script() != null and (MM_PARENT_OK.has(String(a.get_script().resource_path)) or LIFE_OK.has(String(a.get_script().resource_path)))
		if a.get_script() != null and not chaos: return _no("script " + String(a.get_script().resource_path).get_file())
		if not chaos:
			var an := String(a.name).to_lower()
			for k in SKIP_NAMES: if an.contains(k): return _no("parent name")
		a = a.get_parent()
	return a == Game.level

func _no(r: String) -> bool:
	_mm_reason = r
	return false

func _mm_mat(mmi: MultiMeshInstance3D, s: int) -> Material:
	return mmi.material_override if mmi.material_override else mmi.multimesh.mesh.surface_get_material(s)

## Materials are often made fresh for every piece, so pieces that look identical rarely share one.
## Identical materials (same settings and textures) share a key; one a script holds keeps its own,
## since the script may change it later.
var _mkeys := {}
var _sig_props: Array = []
func _mat_key(m: Material) -> String:
	var id := m.get_instance_id()
	if _mkeys.has(id): return _mkeys[id]
	var k := ""
	if refs.has(m) or not (m is StandardMaterial3D): k = "id%d" % id
	else:
		if _sig_props.is_empty():
			for pr in m.get_property_list():
				if pr.usage & PROPERTY_USAGE_STORAGE and pr.name != "resource_name" and pr.name != "resource_local_to_scene" and pr.name != "script":
					_sig_props.append(pr.name)
		var parts := PackedStringArray()
		for pn in _sig_props:
			var v = m.get(pn)
			parts.append(("r%d" % v.get_instance_id()) if v is Resource else str(v))
		k = "|".join(parts).md5_text()
	_mkeys[id] = k
	return k

## Object-space triplanar mapping would slide once the vertices move into the batch's space, so a
## batch of such pieces maps in world space instead (same texture and density, only the offset moves).
var _world_mats := {}
func _batch_mat(key: String, m: Material) -> Material:
	if not (m is StandardMaterial3D): return m
	var sm := m as StandardMaterial3D
	var local1 := sm.uv1_triplanar and not sm.uv1_world_triplanar
	var local2 := sm.uv2_triplanar and not sm.uv2_world_triplanar
	if not (local1 or local2): return m
	if _world_mats.has(key): return _world_mats[key]
	var w := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	if local1: w.uv1_world_triplanar = true
	if local2: w.uv2_world_triplanar = true
	_world_mats[key] = w
	return w

var _jobs: Array = []
var _arr_cache := {}
var _arr_uses := {}    # surface key -> batches still to build from it

func _arr_key(m: Mesh, s: int) -> String:
	return "%d:%d" % [m.get_instance_id(), s]

## A surface's vertex data, fetched once per mesh. Primitive meshes (boxes, cylinders) generate it on
## the CPU; reading an imported mesh back from the graphics card is slow, so each is read only once.
func _arrays(m: Mesh, s: int) -> Array:
	var key := _arr_key(m, s)
	if _arr_cache.has(key): return _arr_cache[key]
	var a: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(s)
	if a.size() > Mesh.ARRAY_VERTEX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array: _arr_cache[key] = a   # flake265: never keep an unreadable one
	return a

## A group's pieces are kept compact until their batch is built (web: ~13k pieces; one small Array with
## a boxed transform per piece, twice over, held ~10 MB through the whole build): the nodes, and per
## piece its surface and its multimesh instance (-1 for a plain mesh). Transform and tint are read from
## the node when the batch is fetched.
static func _group(mat: Material, mk: String, src: GeometryInstance3D) -> Dictionary:
	return { mat = mat, mk = mk, src = src, nodes = [], surf = PackedInt32Array(), inst = PackedInt32Array() }

static func _add(g: Dictionary, n: GeometryInstance3D, s: int, i: int) -> void:
	g.nodes.append(n); g.surf.append(s); g.inst.append(i)   # (in place: an `as` cast would copy a packed array)

static func _part_xf(g: Dictionary, k: int) -> Transform3D:
	var n: GeometryInstance3D = g.nodes[k]
	var i: int = g.inst[k]
	if i < 0: return n.global_transform
	return n.global_transform * (n as MultiMeshInstance3D).multimesh.get_instance_transform(i)

static func _part_col(g: Dictionary, k: int) -> Color:
	var i: int = g.inst[k]
	if i < 0: return Color.WHITE
	var mm := (g.nodes[k] as MultiMeshInstance3D).multimesh
	return mm.get_instance_color(i) if mm.use_colors else Color.WHITE

## a job's pieces -> [vertex arrays, transform into the batch's space, tint] (a job with a piece that
## has gone since gets no parts: _upload drops it)
func _fetch(job: Dictionary) -> void:
	var g: Dictionary = job.g
	var parts := []
	var keys := PackedStringArray()
	var to_local := Transform3D(Basis(), -(job.origin as Vector3))
	var ok := true
	for k in (g.nodes as Array).size():
		var n = g.nodes[k]
		if not is_instance_valid(n) or not (n as Node).is_inside_tree(): ok = false; continue
		var m := _mesh_of(n)
		var s: int = g.surf[k]
		if m == null or s >= m.get_surface_count(): ok = false; continue   # flake265: its mesh changed since it was gathered
		keys.append(_arr_key(m, s))
		if ok:
			var aa := _arrays(m, s)
			if aa.size() <= Mesh.ARRAY_VERTEX or not (aa[Mesh.ARRAY_VERTEX] is PackedVector3Array):   # flake265: no vertex data to read
				if log_on: print("[batch] skipped a batch: no vertex data for %s surface %d" % [(n as Node).get_path(), s])
				ok = false; continue
			parts.append([aa, to_local * _part_xf(g, k), _part_col(g, k)])
	job.keys = keys
	job.parts = parts if ok else []
	job.thin = ok and not job.want_k and preload("res://scripts/level/f1007/f1007.gd").takes(g.mat, get_viewport())

## once a job is built: drop the vertex data no later job needs (web: only the surfaces still to be
## merged stay in memory, instead of every surface of the level at once; wasm memory never shrinks)
func _release(job: Dictionary) -> void:
	for key in job.get("keys", PackedStringArray()):
		_arr_uses[key] = int(_arr_uses.get(key, 1)) - 1
		if _arr_uses[key] <= 0: _arr_cache.erase(key); _arr_uses.erase(key)
	job.keys = PackedStringArray(); job.parts = []

## the worker group task while it runs (-1 otherwise): a level freed mid-build (quit, quit to title)
## waits for it, or the workers would keep reading this freed node ("Bad address index")
var _tid := -1
var _cancel := false
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _tid >= 0:
		_cancel = true
		WorkerThreadPool.wait_for_group_task_completion(_tid)
		_tid = -1

## Worker: one batch's arrays (positions, normals, uvs, optional tangents/colours, indices).
func _build_job(i: int) -> void:
	if _cancel: return
	var job: Dictionary = _jobs[i]
	var V := PackedVector3Array(); var N := PackedVector3Array(); var UV := PackedVector2Array()
	var T := PackedFloat32Array(); var C := PackedColorArray(); var I := PackedInt32Array()
	var want_t: bool = job.want_t
	var want_c: bool = job.want_c
	var want_k: bool = job.want_k
	var U2 := PackedVector2Array(); var K0 := PackedFloat32Array(); var K1 := PackedFloat32Array()
	for p in job.parts:
		var a: Array = p[0]
		var xf: Transform3D = p[1]
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n := vs.size()
		if n == 0: continue
		var base := V.size()
		V.append_array(xf * vs)
		var sc := xf.basis.get_scale()
		var uniform := absf(sc.x - sc.y) < 1e-3 and absf(sc.y - sc.z) < 1e-3
		var flip := xf.basis.determinant() < 0.0
		var ns = a[Mesh.ARRAY_NORMAL]
		if ns != null and (ns as PackedVector3Array).size() == n:
			if uniform:
				N.append_array(Transform3D(xf.basis.orthonormalized() if not flip else xf.basis.inverse().transposed().orthonormalized(), Vector3.ZERO) * (ns as PackedVector3Array))
			else:
				var nb := xf.basis.inverse().transposed()
				for v in (ns as PackedVector3Array): N.append((nb * v).normalized())
		else:
			for k in n: N.append(Vector3.UP)
		var uvs = a[Mesh.ARRAY_TEX_UV]
		if uvs != null and (uvs as PackedVector2Array).size() == n: UV.append_array(uvs)
		else:
			UV.resize(UV.size() + n)
		if want_k:
			# perf67 kitbash: second UV set and the object-space position / normal (CUSTOM0/1) go through unchanged
			var u2 = a[Mesh.ARRAY_TEX_UV2]
			var k0 = a[Mesh.ARRAY_CUSTOM0]
			var k1 = a[Mesh.ARRAY_CUSTOM1]
			if u2 != null and k0 != null and k1 != null and (u2 as PackedVector2Array).size() == n and (k0 as PackedFloat32Array).size() == n * 4 and (k1 as PackedFloat32Array).size() == n * 4:
				U2.append_array(u2); K0.append_array(k0); K1.append_array(k1)
			else:
				U2.resize(U2.size() + n); K0.resize(K0.size() + n * 4); K1.resize(K1.size() + n * 4)
		if want_t:
			var ts = a[Mesh.ARRAY_TANGENT]
			if ts != null and (ts as PackedFloat32Array).size() == n * 4:
				var tsa: PackedFloat32Array = ts
				for k in n:
					var tv: Vector3 = (xf.basis * Vector3(tsa[k * 4], tsa[k * 4 + 1], tsa[k * 4 + 2])).normalized()
					T.append(tv.x); T.append(tv.y); T.append(tv.z); T.append(-tsa[k * 4 + 3] if flip else tsa[k * 4 + 3])
			else:
				for k in n: T.append(1.0); T.append(0.0); T.append(0.0); T.append(1.0)
		if want_c:
			# a multimesh instance's colour tints its vertex colours (the material draws them as albedo)
			var tint: Color = p[2] if p.size() > 2 else Color.WHITE
			var cs = a[Mesh.ARRAY_COLOR]
			if cs != null and (cs as PackedColorArray).size() == n:
				if tint == Color.WHITE: C.append_array(cs)
				else:
					for cv in (cs as PackedColorArray): C.append(cv * tint)
			else:
				for k in n: C.append(tint)
		var idx = a[Mesh.ARRAY_INDEX]
		var ii: PackedInt32Array = idx if idx != null else PackedInt32Array()
		if ii.is_empty():
			ii.resize(n)
			for k in n: ii[k] = k
		var m := ii.size() - ii.size() % 3
		var start := I.size()
		I.resize(start + m)
		if flip:
			for k in range(0, m, 3):
				I[start + k] = base + ii[k]; I[start + k + 1] = base + ii[k + 2]; I[start + k + 2] = base + ii[k + 1]
		else:
			for k in m: I[start + k] = base + ii[k]
	if V.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = UV
	if want_t: arr[Mesh.ARRAY_TANGENT] = T
	if want_c: arr[Mesh.ARRAY_COLOR] = C
	if want_k: arr[Mesh.ARRAY_TEX_UV2] = U2; arr[Mesh.ARRAY_CUSTOM0] = K0; arr[Mesh.ARRAY_CUSTOM1] = K1
	arr[Mesh.ARRAY_INDEX] = I
	if job.get("thin", false): job.thin = preload("res://scripts/level/f1007/f1007.gd").rods(arr)      # f1007: corners of thin bars
	job.out = arr
	job.lods = preload("res://scripts/level/lod556/lod556.gd").lods(arr)   # lod556: far versions (PC)

## pieces with a draw distance batch in smaller cells, so a batch stops drawing about where its pieces would;
## phones use cells twice that size (fewer batches near Vesk, the cut-off moves by a quarter of the range)
func _cell(range_end: float) -> float:
	if range_end <= 0.0: return CELL
	return clampf(range_end * 0.5, 16.0, CELL) if unroll else clampf(range_end * 0.25, 8.0, CELL)

func _kitbash(m: Material) -> bool:
	var sh := (m as ShaderMaterial).shader if m is ShaderMaterial else null
	return sh != null and _shader_kind.get(sh, 0) == 3

func _mesh_of(n: GeometryInstance3D) -> Mesh:
	return (n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else (n as MeshInstance3D).mesh

## a still multimesh's instances join the groups as pieces of their own (each in its own cell); false when
## it moved, changed or hid while it was watched
func _group_mm(c: Array, groups: Dictionary, need: Dictionary) -> bool:
	var mmi: MultiMeshInstance3D = c[0]
	if not mmi.is_inside_tree() or not mmi.is_visible_in_tree() or not mmi.global_transform.is_equal_approx(c[1]): return false
	var mm := mmi.multimesh
	if mm == null or mm.instance_count != c[2] or mm.visible_instance_count >= 0 or not mm.get_instance_transform(0).is_equal_approx(c[3]): return false
	var cs := _cell(mmi.visibility_range_end)
	var nsurf := mm.mesh.get_surface_count()
	var n := 0
	for i in mm.instance_count:
		var xf := mmi.global_transform * mm.get_instance_transform(i)
		if absf(xf.basis.determinant()) < 1e-6: continue   # a hidden (zero-scale) instance draws nothing
		n += 1
		var cell := Vector3i(floori(xf.origin.x / cs), floori(xf.origin.y / cs), floori(xf.origin.z / cs))
		for s in nsurf:
			var mat := _mm_mat(mmi, s)
			var mk := _mat_key(mat)
			var ks := "%s|%d|%s|%d|%d|%d" % [cell, int(cs), mk, mmi.cast_shadow, int(mmi.visibility_range_end), mmi.layers]
			if not groups.has(ks): groups[ks] = _group(mat, mk, mmi)
			_add(groups[ks], mmi, s, i)
	need[mmi] = maxi(1, n * nsurf) if n > 0 else 1 << 30
	return true

func _merge() -> void:
	Game.mem_mark("batcher starts")
	if log_on: print("[batch] start: static %.1f MB" % (OS.get_static_memory_usage() / 1e6))
	var t0 := Time.get_ticks_msec()
	var groups := {}
	var moved := 0
	var need := {}         # node -> surfaces (x instances) that must be merged before it can go
	for c in cands:
		if not is_instance_valid(c[0]): moved += 1; continue
		if c[0] is MultiMeshInstance3D:
			if _group_mm(c, groups, need): continue
			moved += 1; continue
		var mi: MeshInstance3D = c[0]
		if not mi.is_inside_tree() or not mi.is_visible_in_tree(): moved += 1; continue
		if not mi.global_transform.is_equal_approx(c[1]): moved += 1; continue
		var xf := mi.global_transform
		need[mi] = mi.mesh.get_surface_count()
		var cs := _cell(mi.visibility_range_end)
		var cell := Vector3i(floori(xf.origin.x / cs), floori(xf.origin.y / cs), floori(xf.origin.z / cs))
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var mk := _mat_key(mat)
			var ks := "%s|%d|%s|%d|%d|%d" % [cell, int(cs), mk, mi.cast_shadow, int(mi.visibility_range_end), mi.layers]
			if not groups.has(ks): groups[ks] = _group(mat, mk, mi)
			_add(groups[ks], mi, s, -1)
	# a group is built when it merges two or more pieces, or holds a surface of a multi-surface piece
	# (so that piece can go entirely); single-surface pieces alone in their group stay as they are.
	var jobs: Array = []
	var t_group := Time.get_ticks_msec() - t0
	for ks in groups:
		var g: Dictionary = groups[ks]
		var np: int = (g.nodes as Array).size()
		var build: bool = np >= 2
		if not build:
			for p in g.nodes: if need.get(p, 1) > 1 or p is MultiMeshInstance3D: build = true
		if not build: continue
		var mat: Material = g.mat
		var sm := mat as StandardMaterial3D
		# a batch holds at most MAX_VERTS vertices: a cell full of detailed props (up to ~160k vertices
		# in one material) is split, so one batch's arrays stay a few MB while it is built (phone heap)
		# and each piece keeps 16-bit indices
		var cuts := PackedInt32Array([0])     # chunk k is pieces cuts[k] .. cuts[k + 1] - 1
		var verts := 0
		var max_verts := WEB_MAX_VERTS if OS.has_feature("web") else MAX_VERTS
		for k in np:
			var pm := _mesh_of(g.nodes[k])
			var s: int = g.surf[k]
			var n: int = (pm as ArrayMesh).surface_get_array_len(s) if pm is ArrayMesh else 256   # primitives: a few hundred at most
			if verts + n > max_verts and k > cuts[-1]: cuts.append(k); verts = 0
			verts += n
			var key := _arr_key(pm, s)
			_arr_uses[key] = int(_arr_uses.get(key, 0)) + 1
		cuts.append(np)
		for c in cuts.size() - 1:
			var a: int = cuts[c]
			var b: int = cuts[c + 1]
			# (src: a piece of this chunk, for the draw settings; an earlier chunk's pieces may be freed by then)
			var cg: Dictionary = g if cuts.size() == 2 else { mat = g.mat, mk = g.mk, src = g.nodes[a],
				nodes = (g.nodes as Array).slice(a, b), surf = (g.surf as PackedInt32Array).slice(a, b), inst = (g.inst as PackedInt32Array).slice(a, b) }
			var job := { g = cg, origin = _part_xf(cg, 0).origin, keys = PackedStringArray(), parts = [], out = null,
				want_t = (sm.normal_enabled and not sm.uv1_triplanar) if sm else not _kitbash(g.mat),
				want_k = _kitbash(g.mat),
				want_c = sm.vertex_color_use_as_albedo if sm else false }
			jobs.append(job)
	var t_fetch := Time.get_ticks_msec() - t0 - t_group
	if log_on and OS.get_cmdline_user_args().has("--batch-hist"):
		var buckets := [0, 100, 200, 400, 800, 1600, 3200, 6400, 1 << 30]
		var bv := PackedInt32Array(); bv.resize(buckets.size()); var bp := PackedInt32Array(); bp.resize(buckets.size())
		var seen := {}; var uvs := 0; var tvs := 0
		for j in jobs:
			for k in (j.g.nodes as Array).size():
				var pm := _mesh_of(j.g.nodes[k]); var ps: int = j.g.surf[k]
				var nv: int = (pm as ArrayMesh).surface_get_array_len(ps) if pm is ArrayMesh else 256
				tvs += nv
				var kk := _arr_key(pm, ps)
				if not seen.has(kk): seen[kk] = true; uvs += nv
				for b in range(buckets.size() - 1, -1, -1):
					if nv >= buckets[b]: bv[b] += nv; bp[b] += 1; break
		print("[batch-hist] merged vertices %d, unique source meshes' vertices %d" % [tvs, uvs])
		for b in buckets.size(): print("[batch-hist] pieces with >= %d verts: %d pieces, %d verts" % [buckets[b], bp[b], bv[b]])
	if log_on: print("[batch] planned %d jobs: static %.1f MB" % [jobs.size(), OS.get_static_memory_usage() / 1e6])
	# the jobs hold what they need: let the grouping go (every piece's transform, for the whole level)
	var n_cands := cands.size()
	groups.clear(); cands.clear()
	if log_on:
		var np := 0
		for j in jobs: np += (j.g.nodes as Array).size()
		print("[batch] %d parts in jobs, after grouping freed: static %.1f MB" % [np, OS.get_static_memory_usage() / 1e6])
	# the heavy part (moving every vertex into the batch's space) runs on worker threads where the
	# platform has them, otherwise a few ms per frame
	_jobs = jobs
	var root := Node3D.new(); root.name = "StaticBatches"
	Game.level.add_child(root)
	var st := { made = 0, dropped = 0 }
	var gone := {}
	var t_build := 0
	if OS.has_feature("threads") and not OS.get_cmdline_user_args().has("--batch-no-threads"):
		var fetch_t := 0        # load498: the grouping's frame ends here; the reading goes on a few ms a frame (_fetch copes with pieces gone since)
		for job in jobs:
			if preload("res://scripts/level/load498/load498.gd").due(fetch_t):
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				fetch_t = Time.get_ticks_usec()
			_fetch(job)
		t_fetch = Time.get_ticks_msec() - t0 - t_group
		# o924: one core stays free for the game while these run (0.7 s with every core taken gave a row of frames twice as long); `--no-o924` = all of them
		var cores := OS.get_processor_count()
		var share := cores - 1 if cores > 2 and Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-o924") else -1
		_tid = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"batcher", _build_job), jobs.size(), share, true, "batcher")
		while not WorkerThreadPool.is_group_task_completed(_tid):
			if not is_inside_tree(): break     # fix165: a reload took the scene out while the job ran
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		WorkerThreadPool.wait_for_group_task_completion(_tid)
		_tid = -1
		if not is_inside_tree(): return
		t_build = Time.get_ticks_msec() - t0 - t_group - t_fetch
		# hand the meshes to the renderer and retire the originals, a slice per frame
		var slice_t := Time.get_ticks_usec()
		for job in jobs:
			if Time.get_ticks_usec() - slice_t > SLICE_US:
				if not is_inside_tree(): return   # level freed mid-merge (quit to title)
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if not is_inside_tree(): return
				slice_t = Time.get_ticks_usec()
			_upload(job, root, need, gone, st)
	else:
		# no threads (web): build each batch and hand it over at once, so only one batch's merged
		# vertex arrays exist at a time (building them all first peaked at ~200 MB on the phone build,
		# and wasm memory never shrinks again)
		var st0 := Time.get_ticks_usec()
		# the source vertex data is fetched per batch too, and let go once no later batch uses it
		for i in jobs.size():
			_fetch(jobs[i])
			_build_job(i)
			_release(jobs[i])
			_upload(jobs[i], root, need, gone, st)
			jobs[i] = null   # done: its pieces and transforms go now, not after the last batch
			if Time.get_ticks_usec() - st0 > SLICE_US:
				if not is_inside_tree(): return
				await get_tree().process_frame; st0 = Time.get_ticks_usec()
		t_build = Time.get_ticks_msec() - t0 - t_group - t_fetch
	var made: int = st.made
	var dropped: int = st.dropped
	_jobs = []; _arr_cache.clear(); _arr_uses.clear()
	if log_on: print("[batch] built: static %.1f MB, peak %.1f MB" % [OS.get_static_memory_usage() / 1e6, OS.get_static_memory_peak_usage() / 1e6])
	if log_on: print("[batch] timings: group %d ms, fetch %d ms, build+upload %d ms" % [t_group, t_fetch, t_build])
	if log_on: print("[batch] %d batches replace %d of %d pieces (%d moved/hidden, skipped) in %d ms" % [made, dropped, n_cands, moved, Time.get_ticks_msec() - t0])
	Game.mem_mark("batcher done")
	_mkeys.clear()
	if not OS.get_cmdline_user_args().has("--batch-why"): refs = {}
	done = true

## one built batch -> a MeshInstance3D under `root`; the pieces it replaces go once all their surfaces are in
func _upload(job: Dictionary, root: Node3D, need: Dictionary, gone: Dictionary, st: Dictionary) -> void:
	var g: Dictionary = job.g
	var ok: bool = job.out != null
	for p in g.nodes: if not is_instance_valid(p) or not (p as Node).is_inside_tree(): ok = false
	if not ok:
		job.out = null; job.parts = []
		return
	var src: GeometryInstance3D = g.src
	var am := ArrayMesh.new()
	var fl := 0
	if job.want_k: fl = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	# mem104 (phone heap): the batches are most of the level's vertex data, which the web build keeps in the wasm heap. Compressed
	# attributes store positions as 16 bit within the batch's own box (~1 mm over a 64 m cell) and UVs as 16 bit: 20 instead of
	# 28 bytes a vertex. (Kitbash batches carry CUSTOM data and stay as they are.)
	if job.get("thin", false): fl = Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if unroll and not no_mem104 and not job.want_k: fl |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.out, [], job.get("lods", {}), fl)
	am.surface_set_material(0, _batch_mat(g.mk, g.mat))
	preload("res://scripts/level/draw498/draw498.gd").keep(am, job.out)   # draw505
	preload("res://scripts/level/g1034/g1034.gd").offer(am, job.out, job.get("lods", {}), am.surface_get_material(0))   # g1034: thin rods stay a pixel wide
	const I831 := preload("res://scripts/level/i831/i831.gd")      # i831: shots ask for the pieces, not for the joined mesh's box
	var cubes: Array[Transform3D] = []
	if I831.usable() and (job.parts as Array).size() == (g.nodes as Array).size():
		for k in (g.nodes as Array).size(): cubes.append_array(preload("res://scripts/level/i947/i947.gd").parts(g.nodes[k], _mesh_of(g.nodes[k]), job.parts[k][1]))
	job.out = null; job.parts = []
	var out := MeshInstance3D.new(); out.mesh = am; out.name = "Batch%d" % st.made
	if job.get("thin", false): out.set_meta(&"f1007", true)
	if not cubes.is_empty(): out.set_meta(I831.PARTS, cubes)
	out.cast_shadow = src.cast_shadow; out.layers = src.layers; out.gi_mode = src.gi_mode
	out.visibility_range_end = src.visibility_range_end
	out.visibility_range_end_margin = src.visibility_range_end_margin
	out.visibility_range_fade_mode = src.visibility_range_fade_mode if src is MeshInstance3D else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	out.position = job.origin
	root.add_child(out)
	st.made += 1
	for p in g.nodes:
		var mi: GeometryInstance3D = p
		gone[mi] = int(gone.get(mi, 0)) + 1
		if gone[mi] == need.get(mi, 1):
			st.dropped += 1
			if mi is MultiMeshInstance3D: mi.queue_free(); continue
			# a piece that holds other nodes (its collision, child pieces) stays as an empty holder
			if mi.get_child_count() > 0: mi.set_meta(&"drawn_in", out.get_instance_id()); (mi as MeshInstance3D).mesh = null     # i695: its collider still tells what is drawn
			else: mi.queue_free()
