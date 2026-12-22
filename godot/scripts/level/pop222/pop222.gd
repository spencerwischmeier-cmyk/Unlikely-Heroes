extends Node
## pop222: distance pop-in on the PC tier (Forward+ only, like pc126; `--pop222-force` runs it on
## gl_compatibility for test stills). `--no-pop222` turns it off.
##
## Most props, clutter batches and kit pieces stop drawing at a fixed distance (zzz_perf by size, x1.6 on PC by
## pc126: 88 / 144 / 240 m, plus the look passes' own ranges). They vanished in one frame: on the story route the
## camera crossed about 1,200 of those cut-offs in view (pop222_probe). pc126 kept the engine's own fade opt-in
## because it renders the piece alpha-blended in the transparent pass while it fades.
##
## Here, once pc126 has widened the ranges, every still piece with a draw distance of 60 m or more gets
## its plain opaque materials swapped for copies that dither themselves away (BaseMaterial3D distance fade,
## PIXEL_DITHER, or the same dither added to a copy of the level's own surface shaders: opaque, no sorting, TAA
## smooths the pattern). A StandardMaterial3D fade would also wipe the piece's shadow, so those pieces get a
## shadows-only child with the old materials (see _shadow_twin). The fade runs from FADE_LEN before the cut to
## the cut, measured per pixel. The cut itself is against the piece's centre, so the fade ends at
## end - radius: by the time the piece stops drawing, it is gone. Copies are shared per
## (material, cut-off, size step), so there are few new materials and no new draws. Pieces whose material a
## script may change later (emissive, transparent, shader, scripted owners such as reactive props or life
## scenes) are left as they were.
## `--pop222-log` prints what it changed.

const Device := preload("res://scripts/device.gd")
const S427 := preload("res://scripts/level/spike427/spike427.gd")
const D507 := preload("res://scripts/level/draw507/draw507.gd")
const MIN_END := 60.0
const ALLOW := ["level_skyharbor.gd", "zzz_batcher.gd", "sign_dress.gd", "ground.gd", "terrace_polish.gd", "plaza_hub.gd",
	"yard_look.gd", "docks_look.gd", "mast_look.gd", "market_look.gd", "gardens_look.gd", "arena_look.gd", "look52_kit.gd",
	"row_look52.gd", "react44.gd", "react73.gd", "look46.gd", "look47.gd", "look64.gd", "look68.gd", "y_terrace_look.gd", "junk_kit.gd"]

var _a := OS.get_cmdline_user_args()
var _stack: Array = []
var _t := 0.0
var _waiting := true
var _copies := {}       # key -> Material
static var _shaders := {}      # source shader id -> [source, copy with the dither fade at the top of fragment()] (kept over a level reload: warm500)
## the level's own opaque surface shaders (kit-bash pieces, painted steel, crisp containers, scrap): a copy of the
## shader gets the same dither fade as the standard materials, driven by the uniform p222_fade (near, far)
const SHADERS := ["kitbash.gdshader", "painted_steel.gdshader", "container_crisp.gdshader", "scrap.gdshader"]
const VERT_CODE := """
	p222_cam_d = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);   // pop222: main camera, also in shadow passes
"""
const FADE_CODE := """
	{ // pop222: dither away between p222_fade.x and p222_fade.y metres from the main camera (interleaved gradient noise, TAA smooths it)
		float p222_d = p222_cam_d;
		if (p222_fade.y > 0.0 && p222_d > p222_fade.x) {
			float p222_k = clamp((p222_fade.y - p222_d) / max(0.01, p222_fade.y - p222_fade.x), 0.0, 1.0);
			if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > p222_k) discard;
		}
	}
"""
var n_geo := 0
var n_twins := 0
var _std := false
var n_skip := {}
var L: Node
var d498: Node       # draw498.gd, or null

func _ready() -> void:
	L = get_parent()

static func fade_len(end: float) -> float:
	return clampf(end * 0.16, 10.0, 36.0)

func _process(dt: float) -> void:
	if _waiting:
		_t += dt
		if _t < 5.0: return
		var pc: Node = L.get_node_or_null("Pc126")
		if pc and pc.is_processing() and _t < 200.0: return   # pc126 widens ranges first (it waits for the batcher)
		if pc == null:
			var m = Game.main
			var b = m.get_node_or_null("ZzzBatcher") if m else null
			if b != null and "done" in b and not b.done and _t < 200.0: return
		_waiting = false
		_stack = [L.get_instance_id()]
		return
	var budget := 600
	var t427 := Time.get_ticks_usec()
	while budget > 0 and not _stack.is_empty():
		if S427.ON and budget < 600 and Time.get_ticks_usec() - t427 > S427.SLICE_US: break   # spike427: also stop when 2.5 ms are spent
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or n.name == "SkyWorld": continue
		budget -= 1
		var s: Script = n.get_script()
		if s and n != L and not ALLOW.has(String(s.resource_path).get_file()): continue   # scripted owners keep their pieces
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is GeometryInstance3D and s == null:
			if D507.ON and n is MeshInstance3D: D507.share(n)   # draw507: equal shapes share one mesh
			_fade(n)
			if d498 != null and n is MeshInstance3D and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: d498.casters.append(n.get_instance_id())   # draw498
	if _stack.is_empty():
		if _a.has("--pop222-log"):
			print("[pop222] dither fade on %d pieces (%d shadow twins), %d material copies; skipped %s" % [n_geo, n_twins, _copies.size(), n_skip])
		if D507.ON: D507.done(L)
		set_process(false)

func _skip(why: String) -> void:
	n_skip[why] = int(n_skip.get(why, 0)) + 1

func _fade(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D: return
	var end := g.visibility_range_end
	if end < MIN_END: return
	if g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED: return _skip("own fade")
	if g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty(): return _skip("LOD step")   # a far stand-in: leave the hand-over alone
	var ab := g.get_aabb()
	var sc := g.global_transform.basis.get_scale()
	var r := (ab.size * sc).length() * 0.5
	if r > end * 0.4: return _skip("too wide")
	var step := ceilf(r / 4.0) * 4.0
	var far := end - step - 1.0                  # fully gone here (per pixel), before the centre reaches `end`
	var near := far - fade_len(end)              # starts to dither here
	_std = false
	var orig_over: Material = g.material_override
	var orig_surf: Array = []
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for i in (g as MeshInstance3D).mesh.get_surface_count(): orig_surf.append((g as MeshInstance3D).get_surface_override_material(i))
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null: return
		if mi.material_override:
			var m := _copy(mi.material_override, near, far, end, step)
			if m == null: return _skip("material")
			mi.material_override = m
		else:
			var ms: Array = []
			for i in mi.mesh.get_surface_count():
				var src: Material = mi.get_surface_override_material(i)
				if src == null: src = mi.mesh.surface_get_material(i)
				var m := _copy(src, near, far, end, step)
				if m == null: return _skip("material")
				ms.append(m)
			for i in ms.size(): mi.set_surface_override_material(i, ms[i])
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: return
		var src: Material = g.material_override
		if src == null:
			if mm.mesh.get_surface_count() != 1: return _skip("multi-surface multimesh")
			src = mm.mesh.surface_get_material(0)
		var m := _copy(src, near, far, end, step)
		if m == null: return _skip("material")
		g.material_override = m
	else:
		return
	if _std and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: _shadow_twin(g, orig_over, orig_surf)
	g.set_meta(&"pop222", true)
	n_geo += 1

## A StandardMaterial3D's distance fade also runs in the shadow pass, measured from the light's camera, so a
## faded piece lost its shadow everywhere (checked in Forward+). The faded piece stops casting, and a child
## with the original materials casts it instead (shadows only, same draw distance, follows the piece). The
## custom shaders measure from the main camera in vertex() and need no twin.
func _shadow_twin(g: GeometryInstance3D, over: Material, surf: Array) -> void:
	var t: GeometryInstance3D
	if g is MeshInstance3D:
		var mt := MeshInstance3D.new(); mt.mesh = (g as MeshInstance3D).mesh
		for i in surf.size(): if surf[i]: mt.set_surface_override_material(i, surf[i])
		t = mt
	else:
		var mm := MultiMeshInstance3D.new(); mm.multimesh = (g as MultiMeshInstance3D).multimesh
		t = mm
	t.name = "P222Shadow"
	t.material_override = over
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	t.layers = g.layers                                  # set before it enters the tree (pc-crash rule)
	t.visibility_range_end = g.visibility_range_end; t.visibility_range_end_margin = g.visibility_range_end_margin
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(t)
	n_twins += 1
	if d498 != null and t is MeshInstance3D: d498.twins.append(t.get_instance_id())   # draw498: drawn in groups

## an opaque StandardMaterial3D copy that dithers out between near and far (null: leave this piece alone)
func _copy(src: Material, near: float, far: float, end: float, step: float) -> Material:
	if src is ShaderMaterial and (src as ShaderMaterial).shader and SHADERS.has(String((src as ShaderMaterial).shader.resource_path).get_file()):
		return _copy_shader(src as ShaderMaterial, near, far, end, step)
	if not (src is StandardMaterial3D):
		_skip("m:" + ("null" if src == null else ("shader:" + String((src as ShaderMaterial).shader.resource_path).get_file() if src is ShaderMaterial and (src as ShaderMaterial).shader else src.get_class())))
		return null
	var s := src as StandardMaterial3D
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: _skip("m:transparent"); return null
	if s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: _skip("m:own fade"); return null
	if s.emission_enabled: _skip("m:emissive"); return null
	if s.next_pass != null: _skip("m:next pass"); return null
	_std = true
	var key := "%d|%d|%d" % [s.get_instance_id(), int(end), int(step)]
	var c: StandardMaterial3D = _copies.get(key)
	if c == null:
		c = s.duplicate() as StandardMaterial3D
		c.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		c.distance_fade_min_distance = far     # min > max: fades OUT with distance, gone at `min`
		c.distance_fade_max_distance = near
		_copies[key] = c
	return c

func _copy_shader(src: ShaderMaterial, near: float, far: float, end: float, step: float) -> Material:
	var key := "%d|%d|%d" % [src.get_instance_id(), int(end), int(step)]
	var c: ShaderMaterial = _copies.get(key)
	if c: return c
	var had: Array = _shaders.get(src.shader.get_instance_id(), [])
	var sh: Shader = had[1] if not had.is_empty() else null
	if sh == null:
		var code := src.shader.code
		var at := code.find("void fragment() {")
		var vt := code.find("void vertex() {")
		if at < 0 or vt < 0 or vt > at or code.contains("p222_fade"): _skip("m:shader layout"); return null
		at += "void fragment() {".length()
		code = code.substr(0, at) + FADE_CODE + code.substr(at)
		vt += "void vertex() {".length()
		code = code.substr(0, vt) + VERT_CODE + code.substr(vt)
		var u := code.find("\nvoid ")
		code = code.substr(0, u) + "\nuniform vec2 p222_fade = vec2(0.0, -1.0);\nvarying float p222_cam_d;" + code.substr(u)
		sh = Shader.new(); sh.code = code
		_shaders[src.shader.get_instance_id()] = [src.shader, sh]
	c = src.duplicate() as ShaderMaterial
	c.shader = sh
	for u in src.shader.get_shader_uniform_list():   # the copy's values, under the new shader
		c.set_shader_parameter(u.name, src.get_shader_parameter(u.name))
	c.set_shader_parameter("p222_fade", Vector2(near, far))
	_copies[key] = c
	if _a.has("--pop222-check"):
		for u in src.shader.get_shader_uniform_list():
			if u.usage & PROPERTY_USAGE_GROUP or u.usage & PROPERTY_USAGE_SUBGROUP: continue
			var a = src.get_shader_parameter(u.name); var b = c.get_shader_parameter(u.name)
			if a != b: print("[pop222-check] %s %s: %s -> %s" % [src.shader.resource_path.get_file(), u.name, a, b])
	return c
