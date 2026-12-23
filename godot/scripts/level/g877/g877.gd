extends Node
## g877 (`--no-g877` leaves it out; PC, Forward+ like pop222): no colour jump when a group of props starts to thin out in the distance.
## A group with the engine's own fade (visibility_range_fade_mode, about 2,500 of them: pop493, o641, g778 ...) is drawn as a see-through
## thing from the first metre of its fade on, and those don't write depth. So its back walls and insides, drawn after its front, showed
## through while it was still all but solid: the viaduct's brown wall turned orange at 194 m, warehouse fronts, the kiosk, the tram car,
## parasols and the garden flowers changed colour too. Their materials write depth always now. For a solid thing nothing changes: it did.
## Runs once, after the passes that give groups a fade and while no story fight runs. The switch makes another shader of a look, and the
## frame that first draws one waits for it. So warm500 draws them behind the title or the loading screen too (warm(): LIST and MADE, the
## looks these groups have by the time this runs, with their vertex layouts), and a material that isn't on the lists stays as it is.
## Not touched: see-through materials, cut-outs, signs. `--g877-log` prints what it changed and the looks it left out ("LEFT", for the lists).
const FIGHT := preload("res://scripts/level/docks105/fight_clear.gd")
const LOG := preload("res://scripts/level/warm500/warm500_log.gd")   # key(): which switches make a look
const MAX_WAIT := 260.0      # s, for the other passes (g778 gives up at 240)
const FIGHT_WAIT := 180.0    # s, for a story fight to end
const SLICE_US := 1000       # of looking through the level, a frame
const PER_FRAME := 8         # materials switched a frame
## "<look> @<layout>", as warm500's log has them (without the switch)
const LIST := """
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat @prim
std shading_mode=1 normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @prim
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @prim
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat @34359742471/3
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat @34359738375/3
std shading_mode=1 vertex_color_use_as_albedo texture_filter=3 texture_repeat @34359742479/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std shading_mode=1 texture_filter=3 texture_repeat @prim
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @34359742471/3
std shading_mode=1 emission_enabled emission_operator=1 texture_filter=3 texture_repeat @prim
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo backlight_enabled texture_filter=3 texture_repeat @34359742479/3
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @34359742471/3
shader res://shaders/ground.gdshader @prim
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @34359742465/3
std cull_mode=2 shading_mode=1 normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742471/3
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb backlight_enabled texture_filter=3 texture_repeat @34359742479/3
std cull_mode=2 shading_mode=1 emission_enabled texture_filter=3 texture_repeat @prim
std shading_mode=1 normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @prim
std shading_mode=1 texture_filter=3 texture_repeat @34359742471/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @prim
std shading_mode=1 normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @prim
shader res://shaders/worn_surface.gdshader @34359742471/3
shader res://shaders/g637_stone.gdshader @34359742527/3
std shading_mode=1 normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
std shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb texture_filter=3 texture_repeat @34359742479/3
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo backlight_enabled texture_filter=3 texture_repeat @34359738383/3
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @prim
shader res://scripts/level/grit605/grit605.gdshader @34359742471/3
std shading_mode=1 texture_filter=3 texture_repeat @34359742495/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
std shading_mode=1 rim_enabled backlight_enabled texture_filter=3 texture_repeat @34359742471/3
shader res://scripts/level/sack607/sack607.gdshader @prim
std shading_mode=1 emission_enabled texture_filter=3 texture_repeat @34896613383/3
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34896613383/3
shader res://scripts/level/front502/front502.gdshader @34359742527/3
std cull_mode=2 shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb emission_enabled rim_enabled texture_filter=3 texture_repeat @34359738383/3
std cull_mode=2 shading_mode=1 texture_filter=3 texture_repeat @34896613383/3
std shading_mode=1 rim_enabled backlight_enabled texture_filter=3 texture_repeat @prim
shader res://scripts/level/g634/grating.gdshader @prim
std shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359738383/3
std shading_mode=1 texture_filter=3 texture_repeat @34359738383/3
std shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb texture_filter=3 texture_repeat @34359738383/3
shader res://shaders/ground.gdshader @34359742471/3
shader res://scripts/level/sharp182/container_crisp.gdshader @34359742479/3
std cull_mode=2 shading_mode=1 normal_enabled rim_enabled uv1_triplanar texture_filter=5 texture_repeat @prim
std emission_enabled emission_operator=1 texture_filter=5 texture_repeat @prim
std shading_mode=1 normal_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359742527/3
std shading_mode=1 normal_enabled uv1_triplanar uv1_world_triplanar texture_filter=5 texture_repeat @prim
std cull_mode=2 shading_mode=1 normal_enabled texture_filter=5 texture_repeat metallic_texture_channel=2 roughness_texture_channel=1 @34896613399/3
shader res://shaders/worn_surface.gdshader @prim
std shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb texture_filter=3 texture_repeat @34359742527/3
std shading_mode=1 emission_enabled emission_operator=1 texture_filter=3 texture_repeat @34359742471/3
shader res://scripts/level/gond527/gond527.gdshader @34359742471/3
shader res://scripts/level/barge548/barge548.gdshader @34359742471/3
std emission_enabled texture_filter=3 texture_repeat @prim
shader res://shaders/g647/scrap.gdshader @34359742527/3
std shading_mode=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @34359742519/3
shader res://scripts/level/front502/front502.gdshader @34359738431/3
shader res://scripts/level/pad549/pad549.gdshader @34359742471/3
std shading_mode=1 vertex_color_use_as_albedo vertex_color_is_srgb normal_enabled clearcoat_enabled detail_enabled detail_blend_mode=3 uv1_triplanar texture_filter=5 texture_repeat @34359738383/3
shader res://shaders/g647/scrap.gdshader @34896613431/3
shader res://shaders/g636_lawn.gdshader @34359742479/3
shader res://scripts/level/shed556/shed556.gdshader @prim
shader res://scripts/level/shed556/shed556.gdshader @34359742471/3
shader res://shaders/g637_stone.gdshader @34359742471/3
shader res://scripts/level/office584/office584.gdshader @34359742471/3
shader res://shaders/g743_iron.gdshader @prim
shader res://shaders/kitbash.gdshader @kit
shader res://scripts/level/bale604/bale604.gdshader @34896613431/3
shader res://shaders/g636_lawn.gdshader @prim
std shading_mode=1 emission_enabled emission_operator=1 normal_enabled uv1_triplanar texture_filter=5 texture_repeat @prim
shader res://shaders/g637_stone.gdshader @34359738375/3
"""
## shaders made in code: the hash of their text -> the layouts. A text that has changed since stays without the switch.
const MADE := {
	1161457870: ["prim"],      # TerraceLook/*
	3706571716: ["34359742471/3", "prim"],      # Spread_west/RoofGardens/*/P532_plank
	535357393: ["prim", "34359742471/3"],      # StaticBatches/Batch550
	3306354099: ["34359742471/3"],      # Spread_west/RoofGardens/*/*
	4275339633: ["34359738383/3", "34359742471/3", "prim"],      # Spread_west/RoofGardens/MM_petal_ff80bf
	2861157811: ["34359738383/3", "prim", "34359742471/3"],      # Spread_docks/*
	4238375050: ["34359742495/3"],      # Spread_west/RoofGardens/*
	1633752511: ["prim"],      # Spread_west/MarketTerrace/*/*
	3250642176: ["34359738383/3"],      # Spread_west/MarketTerrace/*
	2926636638: ["34359738383/3"],      # TerraceLook/*
	2435785705: ["34359742495/3"],      # Spread_west/MarketTerrace/*
	4157471375: ["34359742519/3"],      # Spread_west/MarketTerrace/*
	4132959935: ["prim"],      # Spread_docks/*/wind_turbine2/wind_turbin
	2892771681: ["prim"],      # Look47/L47_box_rusty
	614341169: ["prim"],      # Look47/L47_lamp_blink_w
	405071311: ["34359738399/3"],      # Spread_mast/MastPylon/*
	1792428355: ["prim", "34359742471/3"],      # Spread_yard/Ladle/*
	3654898659: ["34359742471/3"],      # RoutesLook/Route_dish_rt_pennant_b
	1831806021: ["34359742471/3"],      # RoutesLook/Route_dish_rt_pennant_c
	1524793392: ["34359742479/3"],      # Life147Cables
}

static var _shaders := {}    # shader text -> the shader that writes depth (kept over a reload: the same few texts)
static var _warm := {}       # "<look>@<layout>" that warm500 has drawn
var L: Node
var done := false
var n := {groups = 0, materials = 0, left = 0}
var _mats: Array[int] = []   # ids of the materials to switch
var _lays := {}              # material id -> the vertex layouts it is drawn with
var _of := {}                # mesh id -> the layout of each surface
var _layout: GDScript = load("res://scripts/level/warm500/warm500.gd")      # (it preloads this file)

func _ready() -> void:
	L = get_parent()
	_run()

func _wait(s: float) -> bool: return await preload("res://scripts/level/flake265/flake265.gd").wait(self, s)
func _frame() -> bool: return await preload("res://scripts/level/flake265/flake265.gd").frame(self)

func _run() -> void:
	if not await _wait(21.0): return
	var t := 21.0
	while t < MAX_WAIT and not _others_done():
		t += 1.0
		if not await _wait(1.0): return
	t = 0.0
	while t < FIGHT_WAIT and FIGHT.fighting():
		t += 1.0
		if not await _wait(1.0): return
	if not await _collect(): return
	var left := {}
	for id in _mats:
		var m := instance_from_id(id) as Material
		if m == null: continue
		var k := _look(m)
		var cold: Array = _lays[id].keys().filter(func(l): return not _warm.has(k + "@" + l))
		if cold.is_empty():
			_deep(m); n.materials += 1
			if n.materials % PER_FRAME == 0 and not await _frame(): return
		else:
			n.left += 1
			for l in cold: left["%s @%s" % [k, l]] = true
	if OS.get_cmdline_user_args().has("--g877-log"):
		print("[g877] ", n)
		for k in left: print("[g877] LEFT ", k)
	_mats.clear(); _lays.clear(); _of.clear()
	done = true

func _others_done() -> bool:
	if L.has_node(^"Warm500"): return false      # still drawing the looks (it frees itself; a PC's very first launch takes long)
	for k in ["Zone585", "O641", "O740", "G778"]:
		var w := L.get_node_or_null(k)
		if w and not w.done: return false
	return true

## the solid materials of every group with the engine's fade, and the vertex layouts each is used with anywhere, a slice a frame
func _collect() -> bool:
	var stack: Array[int] = [L.get_instance_id()]      # ids: a node may be freed between two frames
	var fades := {}      # material id -> to be switched
	var t := Time.get_ticks_usec()
	while not stack.is_empty():
		if Time.get_ticks_usec() - t > SLICE_US:
			if not await _frame(): return false
			t = Time.get_ticks_usec()
		var q := instance_from_id(stack.pop_back()) as Node
		if q == null: continue
		for c in q.get_children(): stack.append(c.get_instance_id())
		if q is MeshInstance3D or q is MultiMeshInstance3D: _take(q, fades)
	for id in fades: if fades[id]: _mats.append(id)
	return true

func _take(g: GeometryInstance3D, fades: Dictionary) -> void:
	var one := g as MeshInstance3D
	var mm := g as MultiMeshInstance3D
	var me: Mesh = one.mesh if one else (mm.multimesh.mesh if mm.multimesh else null)
	if me == null: return
	var fading := g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF and g.visibility_range_end > 0.0 \
		and not String(g.name).containsn("sign")
	if fading: n.groups += 1
	if not _of.has(me.get_instance_id()):
		var ls: Array[String] = []
		for s in me.get_surface_count(): ls.append(_layout.layout(me, s))
		_of[me.get_instance_id()] = ls
	var lays: Array[String] = _of[me.get_instance_id()]
	for s in lays.size():
		var m: Material = g.material_override
		if m == null and one: m = one.get_surface_override_material(s)
		if m == null: m = me.surface_get_material(s)
		if m == null: continue
		var id := m.get_instance_id()
		if not _lays.has(id): _lays[id] = {}
		_lays[id][lays[s]] = true
		if fading and not fades.has(id): fades[id] = _solid(m)

static func _look(m: Material) -> String:
	if m is BaseMaterial3D: return LOG.key(m)
	var s := (m as ShaderMaterial).shader
	return "shader " + s.resource_path if s.resource_path != "" else str(s.code.hash())

## called by warm500: its _want() draws a look once behind the title or the loading screen and keeps it
static func warm(w) -> void:
	for l in LIST.split("\n", false):
		var look := l.get_slice(" @", 0)
		var m: Material
		if look.begins_with("shader "):
			if not ResourceLoader.exists(look.trim_prefix("shader ")): continue      # (of a piece that isn't in)
			m = ShaderMaterial.new(); (m as ShaderMaterial).shader = load(look.trim_prefix("shader "))
		else: m = w._from_key(look)
		_want(w, m, look, l.get_slice(" @", 1))
	var made := {}
	for id in w._swayed: _made(made, instance_from_id(id) as Shader)
	for k in w._held: if w._held[k] is ShaderMaterial: _made(made, (w._held[k] as ShaderMaterial).shader)
	for h in made:
		for lay in MADE[h]:
			var m := ShaderMaterial.new(); m.shader = made[h]
			_want(w, m, str(h), lay)

static func _made(out: Dictionary, s: Shader) -> void:
	if s and s.resource_path == "" and MADE.has(s.code.hash()): out[s.code.hash()] = s

static func _want(w, m: Material, look: String, lay: String) -> void:
	if not _solid(m): return
	_deep(m); w._want(m, null, lay); _warm[look + "@" + lay] = true

static func _solid(m: Material) -> bool:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.blend_mode == BaseMaterial3D.BLEND_MODE_MIX \
			and b.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY and not b.no_depth_test
	var s := (m as ShaderMaterial).shader if m is ShaderMaterial else null
	if s == null or not s.code.contains("shader_type spatial;"): return false
	for w in ["ALPHA", "blend_add", "blend_sub", "blend_mul", "blend_premul", "depth_draw_", "depth_test_disabled"]: if s.code.contains(w): return false
	return true

static func _deep(m: Material) -> void:
	if m is BaseMaterial3D: (m as BaseMaterial3D).depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	elif (m as ShaderMaterial).shader: (m as ShaderMaterial).shader = _deep_shader((m as ShaderMaterial).shader)

static func _deep_shader(s: Shader) -> Shader:
	if s.code.contains("depth_draw_always"): return s
	if not _shaders.has(s.code):
		var c := Shader.new()
		c.code = s.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode depth_draw_always;")
		c.set_path_cache(s.resource_path)      # footsteps, sparks and others tell a surface by its shader's file name
		_shaders[s.code] = c
	return _shaders[s.code]
