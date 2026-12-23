extends Node
## warm500 (2026-12-22): no freeze when a material is first met in mid-play (PC renderer only). `--no-warm500` = off.
## Measured with warm500_log.gd: about 100 new shader looks arrived after Vesk had the controls, nearly all 6-17 s in. On the PC renderer
## the frame that first shows a new look waits for its shader and pipeline. Two passes bring almost all of them:
##   pop222         swaps the materials of props with a draw distance for copies that dither away (another shader each)
##   zzz_batcher    merges small props into one mesh (another vertex layout, and world-space triplanar)
## Both wait for the level to settle, so their looks were first drawn in play. This works out those looks from the level right after
## the build, and draws each one for a few frames in a small off-screen view far below the level (as spawn304 / warm307 do), one more a
## frame while the title or the loading screen is up. Bench on the PC renderer without the level: the first use after that costs nothing
## (52.4 s -> 0 of extra frame time over 10 looks on a software renderer, empty shader cache).
## EXTRA: a few effects' looks that no other warm-up draws. SHADERS: the shader texts wind225 and blast393 rewrite in the first ticks of
## play (every sway shader compiles again there) are rewritten by the same functions at the end of the build, before they are drawn.
## Nothing in the level changes: copies only, thrown away, except one held material a look (it keeps the shader alive).
## `--warm500-dry`: list the looks without drawing (headless); `--warm500-times`: print how long it took; `--warm500-force`: run on another renderer too.
static var ON := not OS.get_cmdline_user_args().has("--no-warm500")
const Device := preload("res://scripts/device.gd")
const LOG := preload("res://scripts/level/warm500/warm500_log.gd")   # key(): which switches make a look
const POP := preload("res://scripts/level/pop222/pop222.gd")
const FR := preload("res://scripts/level/flake265/flake265.gd")
const WIND := preload("res://scripts/level/wind225/wind225.gd")
const BLAST := preload("res://scripts/level/blast393/blast393.gd")
const CRISP := preload("res://scripts/level/sharp182/sharp182.gd")
const CONT := preload("res://scripts/level/sharp182/container_mesh.gd")
const O698 := preload("res://scripts/level/o631/o698.gd")
const O631 := preload("res://scripts/level/o631/o631.gd")
const O1021 := preload("res://scripts/level/o1021/o1021.gd")
const SWAY := preload("res://scripts/level/sway300/sway300.gd")
const MOTION := preload("res://scripts/level/o731/motion731.gd")   # o731b: the programs that move the particles
const PER_FRAME := 1       # looks added to the view a frame (each may take a while on a PC's very first launch)
const KEEP := 4            # frames each one is drawn
const SLICE_US := 100000   # of looking through the level, a frame: 2-4 of the first frames after the build, behind the title or the loading screen
const WIDEN := 1.6         # pc126 widens the draw distances before pop222 reads them
const PRIM := "prim"       # the layout of every PrimitiveMesh and of a merged batch: position, normal, tangent, UV, index
const KIT := "kit"         # a merged batch of kitbash pieces: the same plus UV2 and two custom channels
const PRIM_FMT := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX
const KIT_FMT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
## [switches (warm500_log.gd key()), mesh]
const EXTRA := [
	["std cull_mode=2 vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3", "QuadMesh"],                       # life77 puffs
	["std cull_mode=2 vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale", "QuadMesh"],
	["std transparency=1 blend_mode=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat proximity_fade_enabled distance_fade_mode=1", "QuadMesh"],   # card94 splash
	["std transparency=1 cull_mode=2 vertex_color_use_as_albedo texture_filter=5 texture_repeat billboard_mode=3 billboard_keep_scale proximity_fade_enabled distance_fade_mode=1", "QuadMesh"],
	["std transparency=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat billboard_mode=3 billboard_keep_scale proximity_fade_enabled distance_fade_mode=1", "BoxMesh"],   # fx.gd
	["std transparency=1 blend_mode=1 cull_mode=2 texture_filter=3 texture_repeat billboard_mode=1 billboard_keep_scale distance_fade_mode=1", "QuadMesh"],   # fx59 glows
	["std transparency=1 blend_mode=1 cull_mode=2 texture_filter=3 texture_repeat distance_fade_mode=1", "QuadMesh"],
	["std transparency=1 blend_mode=1 texture_filter=3 texture_repeat", "CylinderMesh"],                 # hornet's beam
	["std transparency=1 cull_mode=2 texture_filter=3 texture_repeat distance_fade_mode=1", "CapsuleMesh"],   # shots
	["std transparency=1 no_depth_test texture_filter=3 texture_repeat billboard_mode=1", "QuadMesh"],   # roller's mark
	["std transparency=1 texture_filter=3 texture_repeat", "TorusMesh"],                                 # react73 ripple
]

## Files the game read from the disk on the frame that first needed them, in mid-play (5-8 ms each with a warm disk cache, on the main
## thread): spike294's worker-thread prewarm takes them too and keeps them, so that frame finds them loaded.
const FILES := ["res://models/citizens/cit_frog.glb", "res://models/citizens/cit_bird.glb", "res://models/citizens/cit_mole.glb", "res://models/citizens/cit_goat.glb",
	"res://models/gardens/garden_bot.glb", "res://models/panic/skycar.glb", "res://models/chars/scrap_bits.glb", "res://models/dockskit/dk_blimp.glb",
	"res://models/citizens/sitlean_frog.res", "res://models/citizens/sitlean_bird.res", "res://models/citizens/sitlean_mole.res", "res://models/citizens/sitlean_goat.res"]
const MUSIC := ["area_junkyard", "area_yard", "area_plaza", "area_terrace", "area_docks", "area_gardens", "area_mast"]
static func files() -> Array:
	var out: Array = []
	if not ON or Device.tier() != "pc": return out
	for t in MUSIC: for k in ["", "_calm"]: out.append(Snd.MUSIC_DIR + t + k + ".ogg")
	for t in ["sting_alert", "sting_clear"]: out.append(Snd.MUSIC_DIR + t + ".ogg")
	if DisplayServer.get_name() != "headless": out.append_array(FILES)   # (headless loses meshes on threaded loads: flake265)
	return out

static var _held := {}      # look -> the material that keeps its shader alive (one each, for the session)
var L: Node3D
var _args := OS.get_cmdline_user_args()
var _bat: Node              # zzz_batcher
var _todo: Array = []       # [material, mesh]
var _motion: Array = []     # motion731's
var _found := 0
var _turn                   # o698's walk (f821: o730's loading screen asks if it is still looking)
var _seen := {}
var _tins := {}             # the containers' plain paints
var _keys := {}             # material id -> its look
var _swayed := {}
var _littered := {}
var _fam := {}             # sway shader id -> sway300's family
var _s300: Node
var _o631 = O631.new() if O631.ON else null
var _wind := false
var _blast := false
var _us := 0
var _t0 := 0

static func wanted() -> bool:
	if not ON or Device.tier() != "pc": return false
	if OS.get_cmdline_user_args().has("--warm500-dry") or _sim >= 0 or OS.get_cmdline_user_args().has("--warm500-force"): return true   # tests: headless, GL
	return DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	L = get_parent()
	_t0 = Time.get_ticks_msec()
	preload("res://scripts/level/o729/o729.gd").warming(self)      # o729: no frame limit on the title until this is done
	_run()

func _run() -> void:
	for i in 5: if not await FR.frame(self): return      # the last late files have built, life147 has hung its cloth (frame 3)
	for k in DocksDressing._tinted:
		if CRISP.on() and String(k).begins_with("container|") and DocksDressing._tinted[k] is StandardMaterial3D: _tins[DocksDressing._tinted[k].get_instance_id()] = true
	var pop: Node = L.get_node_or_null("Pop222")
	_bat = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	_s300 = L.get_node_or_null("Sway300")
	_wind = WIND.on(); _blast = L.get_node_or_null("Blast393") != null
	var stack: Array = [[L.get_instance_id(), true]]   # [node, may pop222 / the batcher touch what is in it]
	var t := Time.get_ticks_usec()
	var t1 := Time.get_ticks_msec()
	while not stack.is_empty():
		if Time.get_ticks_usec() - t > SLICE_US:
			_us += Time.get_ticks_usec() - t
			if not await FR.frame(self): return
			t = Time.get_ticks_usec()
		var e: Array = stack.pop_back()
		var n := instance_from_id(e[0]) as Node
		if n == null or n.name == "SkyWorld": continue
		var s: Script = n.get_script()
		var ok: bool = e[1] and (s == null or n == L or POP.ALLOW.has(String(s.resource_path).get_file()))
		if n is GeometryInstance3D:
			_sway(n)
			MOTION.look(n, _motion)
			if _o631 != null and not O698.ON: _o631.piece(self, n, pop)      # (o698: in a walk of its own, below)
			if _s300 != null: _damp(n)
			if ok and s == null: _predict(n, pop)
		for c in n.get_children(): stack.append([c.get_instance_id(), ok])
	_us += Time.get_ticks_usec() - t
	if CRISP.on() and pop != null:        # containers that are painted later than this
		var cm := ShaderMaterial.new(); cm.shader = load(CRISP.SHADER)
		_shader_looks(cm, _plain_box(), layout(_plain_box(), 0), true, false, pop)
	if _o631 != null and not O698.ON: await _o631.last(self)
	for x in EXTRA: _want(_from_key(x[0]), ClassDB.instantiate(x[1]), PRIM)
	_want(load("res://scripts/level/air150/air150.gd").bird_mat(), load("res://scripts/level/air150/air150.gd").bird_mesh(), layout(load("res://scripts/level/air150/air150.gd").bird_mesh(), 0))
	for m in preload("res://scripts/level/g646/g646.gd").looks(): _want(m, PlaneMesh.new(), PRIM)        # the puddles, far and near
	if preload("res://scripts/level/i658/i658.gd").on(): var q658: QuadMesh = preload("res://scripts/level/i658/i658.gd")._dot(); _want(q658.material, q658, PRIM)        # i658's drops
	if L.has_node(^"G877"): preload("res://scripts/level/g877/g877.gd").warm(self)        # props that fade out in the distance
	var turn = O698.new(self) if _o631 != null and O698.ON else null
	_turn = turn
	if turn != null:
		if DisplayServer.get_name() == "headless" and _sim < 0: await turn.look(pop)
		else: turn.look(pop)      # (goes on while the first looks are drawn)
	if _args.has("--warm500-dry"):
		for x in _todo: print("[warm500] WARM %s @%s" % [LOG.key(x[0]), x[2]])
	var n_looks := _todo.size()
	var frames := 0
	if DisplayServer.get_name() != "headless" or _sim >= 0: frames = await _draw(turn)
	if turn != null: n_looks = _found
	if _args.has("--warm500-times") or _args.has("--warm500-dry"):
		print("[warm500] %d looks prepared, %.0f ms of work to find them, %d frames, from %d to %d ms after the build" % [n_looks, _us / 1000.0, frames, t1 - _t0, Time.get_ticks_msec() - _t0])
	if is_inside_tree(): queue_free()

## the sway shaders' shared wind, blast and touch text, written now and not in the first ticks of play. The passes find it done.
func _sway(g: GeometryInstance3D) -> void:
	if g.material_override != null: _sway_mat(g.material_override, g is MultiMeshInstance3D); return
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		for s in (g as MeshInstance3D).mesh.get_surface_count(): _sway_mat((g as MeshInstance3D).get_active_material(s), false)
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
		var me := (g as MultiMeshInstance3D).multimesh.mesh
		for s in me.get_surface_count(): _sway_mat(me.surface_get_material(s), false)

func _sway_mat(m: Material, litter: bool) -> void:
	if not (m is ShaderMaterial) or not _wind: return
	var sh := (m as ShaderMaterial).shader
	if sh == null: return
	var id := sh.get_instance_id()
	if not _swayed.has(id):
		_swayed[id] = true
		WIND.ensure(); WIND.patch(sh)
		if _o631 != null: _o631.sharp(sh)
		if _s300 != null and SWAY.family(m) != "": _fam[id] = SWAY.family(m)
	if litter and _blast and not _littered.has(id):
		_littered[id] = true
		BLAST._litter(sh)

## sway300 gives the sway pieces near a wall a shader copy that holds them still there, 7 s in
func _damp(g: GeometryInstance3D) -> void:
	var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
	if me == null: return
	var near = null
	for s in me.get_surface_count():
		var m: Material = g.material_override
		if m == null: m = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else me.surface_get_material(s)
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
		var fam: String = _fam.get((m as ShaderMaterial).shader.get_instance_id(), "")
		if fam == "": continue
		if near == null: near = _s300._zones_in((g.global_transform * g.get_aabb()).grow(1.5))
		if not (near as Array).any(func(i): return SWAY.ZONES[i][0] == fam): continue
		var sh: Shader = _s300._damped((m as ShaderMaterial).shader)      # (kept by sway300: it finds this one)
		if sh == null: continue
		var c := ShaderMaterial.new(); c.shader = sh
		_want(c, me, layout(me, s))
		if _o631 != null and layout(me, s) == O631.CUT: _want(c, null, O631.TINTED)      # (cam254's pieces of it)

## the looks pop222 and the batcher will give this piece
func _predict(g: GeometryInstance3D, pop: Node) -> void:
	if not (g is MeshInstance3D or g is MultiMeshInstance3D): return
	var fades: bool = pop != null and g.visibility_range_end * WIDEN >= POP.MIN_END and g.visibility_range_begin <= 0.0 \
		and g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var merges: bool = g is MeshInstance3D and not _args.has("--no-batch")
	if not fades and not merges: return
	var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if (g as MultiMeshInstance3D).multimesh else null)
	if me == null: return
	for s in me.get_surface_count():
		var m: Material = g.material_override
		if m == null: m = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else me.surface_get_material(s)
		if m == null: continue
		var lay := layout(me, s)
		if _tins.has(m.get_instance_id()):          # sharp182 repaints the containers a second in, some with a cleaner mesh
			m = CRISP.crisp(m as StandardMaterial3D)
			_shader_looks(m, CONT.get_mesh(), layout(CONT.get_mesh(), 0), fades, merges, pop)
		if m is ShaderMaterial:
			_shader_looks(m, me, lay, fades, merges, pop)
			continue
		var sm := m as StandardMaterial3D
		if sm == null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.next_pass != null: continue
		var can: bool = fades and sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED and not sm.emission_enabled
		if can: _want(sm, me, lay, true)
		if merges and sm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED:
			var bl: String = PRIM if _o631 == null or not sm.vertex_color_use_as_albedo else O631.TINTED
			_want(sm, me, bl, false, true)
			if can: _want(sm, me, bl, true, true)

func _shader_looks(m: Material, me: Mesh, lay: String, fades: bool, merges: bool, pop: Node) -> void:
	var sh := (m as ShaderMaterial).shader
	if sh == null: return
	var pre := [sh.get_instance_id(), lay, fades, merges]
	if _seen.has(pre): return
	_seen[pre] = true
	var kind: int = _bat._kind_of(sh.code) if merges and _bat != null and _bat._world_shader(m) else 0
	var bl := lay if kind == 0 else (KIT if kind == 3 else PRIM)
	_want(m, me, lay); _want(m, me, bl)
	if not fades or not POP.SHADERS.has(String(sh.resource_path).get_file()): return
	var c := pop._copy_shader(m, 0.0, -1.0, -1.0, 0.0) as Material   # (pop222 keeps one dither copy a shader: this makes it)
	if c != null: _want(c, me, lay); _want(c, me, bl)

static func layout(me: Mesh, s: int) -> String:
	if me is PrimitiveMesh: return PRIM
	if not (me is ArrayMesh): return me.get_class()
	var f := (me as ArrayMesh).surface_get_format(s)
	if (me as ArrayMesh).surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES and (f & 0xFFFFFFFF) == PRIM_FMT: return PRIM
	if (me as ArrayMesh).surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES and (f & 0xFFFFFFFF) == (PRIM_FMT | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | KIT_FMT): return KIT
	return "%d/%d" % [f, (me as ArrayMesh).surface_get_primitive_type(s)]

## one look: `m` as it is, with pop222's dither fade (`fade`) and as the batcher makes it (`batch`: triplanar in world space)
func _want(m: Material, me: Mesh, lay: String, fade := false, batch := false) -> void:
	var world: bool = batch and m is StandardMaterial3D and (((m as StandardMaterial3D).uv1_triplanar and not (m as StandardMaterial3D).uv1_world_triplanar) \
		or ((m as StandardMaterial3D).uv2_triplanar and not (m as StandardMaterial3D).uv2_world_triplanar))
	var same := O1021.same(lay)
	var pre := [m.get_instance_id(), same, fade, world]
	if _seen.has(pre): return
	_seen[pre] = true
	var k := ""
	if m is ShaderMaterial: k = "sh %d" % (m as ShaderMaterial).shader.get_instance_id()
	else:
		k = _keys.get(m.get_instance_id(), "")
		if k == "": k = LOG.key(m); _keys[m.get_instance_id()] = k
		if world: k = k.replace("uv1_triplanar", "uv1_triplanar uv1_world_triplanar").replace("uv2_triplanar", "uv2_triplanar uv2_world_triplanar")
		if fade: k += " fade"
	k += "@" + same
	if _seen.has(k) or _held.has(k): return       # (a level reload: already drawn this session)
	var c: Material = m
	if fade or world:
		var d := m.duplicate() as StandardMaterial3D
		if fade:
			d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			d.distance_fade_min_distance = 200.0; d.distance_fade_max_distance = 100.0
		if world:
			if d.uv1_triplanar: d.uv1_world_triplanar = true
			if d.uv2_triplanar: d.uv2_world_triplanar = true
		c = d
	_seen[k] = true
	_held[k] = c
	_found += 1
	_todo.append([c, _box if lay == PRIM else (_kit_box() if lay == KIT else (O631.box(lay) if me == null or lay == O631.TINTED else me)), lay])

var _box := BoxMesh.new()
var _plain: ArrayMesh
func _plain_box() -> ArrayMesh:           # no UVs
	if _plain != null: return _plain
	var a := _box.get_mesh_arrays(); a[Mesh.ARRAY_TEX_UV] = null
	_plain = ArrayMesh.new(); _plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _plain

var _kit: ArrayMesh
func _kit_box() -> ArrayMesh:
	if _kit != null: return _kit
	var a := _box.get_mesh_arrays()
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	a[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV]
	var cu := PackedFloat32Array(); cu.resize(n * 4)
	a[Mesh.ARRAY_CUSTOM0] = cu; a[Mesh.ARRAY_CUSTOM1] = cu
	_kit = ArrayMesh.new()
	_kit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, KIT_FMT)
	return _kit

static func _from_key(k: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.texture_repeat = false; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if O631.ON: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED      # o631: a key without shading_mode is an unlit look (it was drawn lit)
	for w in k.split(" ").slice(1):
		if w.contains("="): m.set(w.get_slice("=", 0), int(w.get_slice("=", 1)))
		else: m.set(w, true)
	return m

## tests: `--warm500-sim=<ms>` goes through the drawing headless too, each look taking that long
static var _sim := -1
static func _static_init() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--warm500-sim="): _sim = int(a.get_slice("=", 1))

func _draw(turn = null) -> int:
	var vp := SubViewport.new(); vp.size = Vector2i(96, 96); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = false                  # the level's sun, sky and environment: the same variants as in play
	add_child(vp)
	preload("res://scripts/level/warm307/warm307.gd").match_view(vp)
	var root := Node3D.new(); root.position = Vector3(40, -3000, 0); vp.add_child(root)   # (spawn304's view is at x = 0)
	var cam := Camera3D.new(); cam.position = Vector3(0, 0, 4.0); cam.far = 30.0; root.add_child(cam); cam.current = true
	await MOTION.draw(self, root, _motion)
	if not is_inside_tree(): return 0
	var frames := 0
	var live: Array = []
	while not _todo.is_empty() or not live.is_empty() or turn != null and turn.busy:
		for i in (PER_FRAME if turn == null else turn.count()):
			if _todo.is_empty(): break
			var x: Array = _todo.pop_front()
			if x[1] == null:          # o727: a 2D look, on a card
				var card := ColorRect.new(); card.size = Vector2(16, 16); card.material = x[0]; vp.add_child(card); live.append([card, frames + KEEP])
				if _sim > 0: OS.delay_msec(_sim)
				continue
			var mi := MeshInstance3D.new(); mi.mesh = x[1]; mi.material_override = x[0]
			var ab := (x[1] as Mesh).get_aabb()
			var k := 1.0 / maxf(0.01, ab.get_longest_axis_size())
			mi.scale = Vector3.ONE * k
			mi.position = Vector3(-0.6 + 0.4 * (live.size() % 4), 0.0, 0.0) - ab.get_center() * k
			root.add_child(mi); live.append([mi, frames + KEEP])
			if _sim > 0: OS.delay_msec(_sim)
		if not await FR.frame(self): return frames
		frames += 1
		while not live.is_empty() and live[0][1] <= frames: (live.pop_front()[0] as Node).queue_free()
	vp.queue_free()
	return frames
