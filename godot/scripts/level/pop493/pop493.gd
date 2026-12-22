extends Node
## pop493: the pop-in pop222 leaves on purpose (PC tier, Forward+ only, like pop222). `--no-pop493` turns it off.
##
## health493 #5 saw the pop222 route's hard pops go from 313 to 386, from Chaos_arena_fx, Spread_yard and YardLife.
## With node paths in the probe (pop222_probe `--pop222-each`), the pops are of four kinds:
##  * no pop at all: the probe started each piece "inside" its range on every 30 s refresh, so the far pieces in
##    view counted as popping right after it (Chaos_arena_fx at 290 m on a 64 m range). Fixed in the probe.
##  * YardLife (yard_life.gd): cranes, trolley and their containers. pop222 leaves scripted owners alone
##    (the script swaps their materials: the pen locks, crates).
##  * Spread_yard lamps and glass: emissive or transparent StandardMaterial3D, which pop222 leaves alone
##    (scripts may edit those materials, and a copy would not follow).
##  * Chaos_* heat haze quads (chaos.gd, heat_haze.gdshader): a shader pop222 does not know.
## None of these can take a material copy safely, so here they get the engine's own fade instead
## (VISIBILITY_RANGE_FADE_SELF over the pop222 fade length): no material changes, so whatever a script does to
## them still shows. The engine draws a fading piece in the alpha pass, which drops its shadow there, so a
## piece that casts one gets pop222's shadows-only twin (same mesh and materials, same draw distance).
## Signs (SignBoard / SignDress / anything under a Label3D) and particles are not touched.
## `--pop222-log` prints what it changed.
const P222 := preload("res://scripts/level/pop222/pop222.gd")
const P589 := preload("res://scripts/level/pop589/pop589.gd")
const MIN_END := 60.0
const ROOTS := ["Spread_yard"]          # the yard and everything in it (YardLife included)

var L: Node
var n_fade := 0
var n_twin := 0
var n_skip := {}
var _t := 0.0
var _stack: Array = []

func _ready() -> void:
	L = get_parent()

func _process(dt: float) -> void:
	_t += dt
	if _stack.is_empty():
		if _t < 5.0: return
		var p: Node = L.get_node_or_null("Pop222")
		if p and p.is_processing() and _t < 240.0: return   # after pop222: it must keep the pieces it dithers
		for nm in ROOTS:
			var r: Node = L.get_node_or_null(nm)
			if r: _stack.append(r.get_instance_id())
		for c in L.get_children():
			if String(c.name).begins_with("Chaos_"): _stack.append(c.get_instance_id())
			elif String(c.name).begins_with("Geo2") and P589.on(): _stack.append(c.get_instance_id())      # the glow lines on the added railings
		if _stack.is_empty(): set_process(false); return
	var budget := 400
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null: continue
		budget -= 1
		if n is Label3D or String(n.name).begins_with("Sign"): continue   # signs keep their own draw
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is GeometryInstance3D: _fade(n as GeometryInstance3D)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--pop222-log"):
			print("[pop493] engine fade on %d pieces (%d shadow twins); skipped %s" % [n_fade, n_twin, n_skip])
		set_process(false)

func _skip(why: String) -> void:
	n_skip[why] = int(n_skip.get(why, 0)) + 1

func _fade(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D: return
	if g.has_meta(&"pop222") or g.has_meta(&"pop493"): return
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return   # twins, shadow stand-ins
	var end := g.visibility_range_end
	if end < MIN_END: return
	if g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED: return _skip("own fade")
	if g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty(): return _skip("LOD step")
	var r := (g.get_aabb().size * g.global_transform.basis.get_scale()).length() * 0.5
	if r > end * 0.4: return _skip("too wide")
	if g is MeshInstance3D and (g as MeshInstance3D).mesh == null: return
	if g is MultiMeshInstance3D and ((g as MultiMeshInstance3D).multimesh == null or (g as MultiMeshInstance3D).multimesh.mesh == null): return
	if not (g is MeshInstance3D or g is MultiMeshInstance3D): return
	var a := g.get_parent()
	while a != null and a != L:   # a piece under a sign (SignBoard, Label3D) stays as it is
		if a is Label3D or String(a.name).begins_with("Sign"): return _skip("sign")
		a = a.get_parent()
	if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and _casts(g): _twin(g)
	g.visibility_range_end_margin = maxf(g.visibility_range_end_margin, P222.fade_len(end))
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	g.set_meta(&"pop493", true)
	n_fade += 1

## does any of its materials cast a shadow at all (heat haze: shadows_disabled, transparent glass: none)
func _casts(g: GeometryInstance3D) -> bool:
	var ms: Array = [g.material_override]
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			ms.append(m if m else mi.mesh.surface_get_material(i))
	for m in ms:
		if m is StandardMaterial3D and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED: return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader and not (m as ShaderMaterial).shader.code.contains("shadows_disabled") \
				and not (m as ShaderMaterial).shader.code.contains("hint_screen_texture"): return true
	return false

## pop222's shadows-only twin: same mesh and materials and draw distance, no fade, so the shadow stays whole
func _twin(g: GeometryInstance3D) -> void:
	var t: GeometryInstance3D
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		var mt := MeshInstance3D.new(); mt.mesh = mi.mesh
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			if m: mt.set_surface_override_material(i, m)
		t = mt
	else:
		var mm := MultiMeshInstance3D.new(); mm.multimesh = (g as MultiMeshInstance3D).multimesh
		t = mm
	t.name = "P493Shadow"
	t.material_override = g.material_override
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	t.layers = g.layers                                  # set before it enters the tree (pc-crash rule)
	t.visibility_range_end = g.visibility_range_end; t.visibility_range_end_margin = g.visibility_range_end_margin
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(t)
	n_twin += 1
