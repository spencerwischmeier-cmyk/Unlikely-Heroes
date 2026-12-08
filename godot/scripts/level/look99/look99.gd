extends Node
## look99: texture crispness pass (Spencer: make what is there look crisp and clean, no new dressing).
##   - anisotropic filtering on the viewport (the project default is only 2x): ground, decals, rails and walls seen at
##     a grazing angle stay sharp instead of smearing. 8x on PC/web, 4x on phones.
##   - every textured StandardMaterial3D that still used plain "linear + mipmaps" is switched to the anisotropic filter
##     (built code-made materials mostly missed it), swept a few hundred meshes per frame so nothing spikes.
##   - sibling fixes outside this file: Container Row decal textures (look52_kit) and the dock belt texture now get
##     mipmaps (without them the logos, rust streaks and cracks shimmered at range).
## No new geometry, lights or instance uniforms. --no-look99 leaves all of it out; --look99-stats prints counts.
const Device := preload("res://scripts/device.gd")
const PER_FRAME := 300

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look99")

## instance ids, not nodes: the static batcher (systems/zzz_batcher.gd) skips every node a script variable holds, and this
## sweep's list held thousands of them while it ran (mem104)
var _stack: Array = []
var _seen := {}
var _fixed := 0
var _t0 := 0

static func install(L: Node3D) -> void:
	if not on(): return
	var n := new(); n.name = "Look99"
	L.add_child(n)

func _ready() -> void:
	var vp := get_viewport()
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if Device.phone() else Viewport.ANISOTROPY_8X
	_stack.append(get_parent().get_instance_id())
	_t0 = Time.get_ticks_msec()

func _process(_dt: float) -> void:
	var budget := PER_FRAME
	while budget > 0 and not _stack.is_empty():
		var id: int = _stack.pop_back()
		budget -= 1
		var n := instance_from_id(id) as Node
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is GeometryInstance3D: _fix(n)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--look99-stats"):
			print("[look99] upgraded ", _fixed, " materials in ", Time.get_ticks_msec() - _t0, " ms")
		set_process(false)

func _fix(g: GeometryInstance3D) -> void:
	if g.material_override != null: _up(g.material_override)
	if g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			var m := (g as MeshInstance3D).get_surface_override_material(i)
			if m == null: m = g.mesh.surface_get_material(i)
			if m != null: _up(m)

func _up(m: Material) -> void:
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if m is StandardMaterial3D:
		var s: StandardMaterial3D = m
		if s.albedo_texture != null and s.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_fixed += 1
