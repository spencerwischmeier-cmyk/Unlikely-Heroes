extends Node
## aniso366: textures stay sharp at grazing angles and at distance on PC. The viewport already filters 16x anisotropic
## (tex224) with a -0.5 mip bias under TAA (pc126/set260), but anisotropy only reaches samplers that ask for it, and
## mipmaps only exist where the texture has them. The census (aniso366_probe.gd) found:
##  - shader samplers read with plain `filter_linear_mipmap`: the steel/kitbash/scrap pitting normals, the ground and
##    deck macro maps, and the roughness maps in the cloth/paint/brass shader copies. Those blur into a smear on
##    floors, decks and container walls at a grazing angle. They get `filter_linear_mipmap_anisotropic`.
##  - a few StandardMaterials left on LINEAR_WITH_MIPMAPS (the imported docks container): they go anisotropic.
##  (Code-made textures without mipmaps are all GradientTexture2D blobs and strips: smooth, nothing to alias.)
## The import side (mipmaps on sandstone_albedo/normal, used straight on the viaducts and walls, and on the hero_dome
## maps) lives in the .import files, keeps BC7, and can't be toggled at runtime.
## PC tier only (`Device.lite()` builds keep their samplers: anisotropy costs bandwidth on phones). Nothing changes
## after a material has drawn, so no shader compiles twice: the shader files are patched first thing in the build
## (aaa_aniso366.gd, before any copies are made), the level's materials in the late build, and materials of meshes
## added later (route/life tarps, chaos dressing) the moment the mesh enters the tree. A look at 30 s logs leftovers.
## `--no-aniso366` leaves it all out, `--aniso366-log` prints each change.
const Device := preload("res://scripts/device.gd")
const SKIP_NODE := ["Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud"]

static var ON := not OS.get_cmdline_user_args().has("--no-aniso366")
static var log_on := OS.get_cmdline_user_args().has("--aniso366-log")
static var seen := {}
## reload410: `seen` keyed by instance id (never reused), not the material: as objects it held every material of every
## level built this session (none freed after Quit to Title; +~1,400 per reload). Shader files stay held as before
## (their patched code must outlive the level that first used them).
static func _k(r: Object) -> Variant:
	if not preload("res://scripts/level/reload410/reload410.gd").ON or (r is Shader and (r as Shader).resource_path != ""): return r
	return r.get_instance_id()
static var counts := {"shaders": 0, "samplers": 0, "std": 0}
const FILES := ["res://scripts/level/arenafloor/arenafloor_ground.gdshader", "res://scripts/level/sharp182/deck_fill.gdshader", "res://scripts/level/sharp182/container_crisp.gdshader"]

## first thing in the level build: the shared shader files, before anything copies or draws them
static func patch_files() -> void:
	var list: Array = FILES.duplicate()
	for f in preload("res://scripts/level/phone495/res_dir.gd").files("res://shaders/", ["gdshader"]): list.append("res://shaders/" + f)
	for p in list:
		if not ResourceLoader.exists(p): continue
		var sh := load(p) as Shader
		if sh: _patch(sh)

static func wanted() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

var gtime := 0.0
func _physics_process(dt: float) -> void: gtime += dt
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_added)
	while gtime < 30.0: await get_tree().physics_frame
	# what is still plain by now has drawn already: changing it would compile its shader a second time mid-play, so
	# it is only counted (the route/life tarps get their shader swapped by life144/147/route_life after they draw)
	if log_on and Game.level and is_instance_valid(Game.level): print("[aniso366] left plain at 30 s: %s" % [leftovers(Game.level)])
	while gtime < 90.0: await get_tree().physics_frame
	get_tree().node_added.disconnect(_added)
	set_physics_process(false)

func _added(n: Node) -> void:
	if not (n is MeshInstance3D or n is MultiMeshInstance3D) or Game.level == null or not Game.level.is_ancestor_of(n): return
	_take(n, Game.level)
	if preload("res://scripts/level/save397/save397.gd").ON: _take_later.call_deferred(n, Game.level)   # save397: n may be freed by then (a reload)
	else: _take.call_deferred(n, Game.level)          # materials set right after add_child (still before the next draw)

static func run(level: Node) -> void:
	if L454.ON:      # load454: each ancestor's skip test once for the whole pass, not once per piece under it
		var up := L454.Up.new(_skip_one, level)
		for n in level.find_children("*", "GeometryInstance3D", true, false):
			var sk := up.hit(n)
			if L454.CHECK: L454.check("aniso366 skip", sk == _skip(n, level), str(n.get_path()))
			_take(n, level, sk)
	else:
		for n in level.find_children("*", "GeometryInstance3D", true, false): _take(n, level)
	if log_on: print("[aniso366] %s" % [counts])

## save397: the deferred _take, untyped so a node freed in between (a reload) is skipped, not an engine error
static func _take_later(n, level) -> void:
	if is_instance_valid(n) and is_instance_valid(level): _take(n, level)

static func _take(n: Node, level: Node, skip = null) -> void:
		if not is_instance_valid(n) or not (n is MeshInstance3D or n is MultiMeshInstance3D) or (_skip(n, level) if skip == null else skip): return
		var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if (n as MultiMeshInstance3D).multimesh else null)
		var mats: Array = []
		if n.material_override: mats.append(n.material_override)
		if mesh:
			for s in mesh.get_surface_count():
				var m: Material = (n as MeshInstance3D).get_surface_override_material(s) if n is MeshInstance3D else null
				if m == null: m = mesh.surface_get_material(s)
				if m: mats.append(m)
		for m in mats:
			if seen.has(_k(m)): continue
			seen[_k(m)] = true
			if m is ShaderMaterial and (m as ShaderMaterial).shader: _patch((m as ShaderMaterial).shader)
			elif m is BaseMaterial3D: _std(m as BaseMaterial3D, n)

static func leftovers(level: Node) -> Array:
	var out: Array = []
	for n in level.find_children("*", "GeometryInstance3D", true, false):
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or _skip(n, level): continue
		var m = n.material_override
		if m is ShaderMaterial and m.shader and not seen.has(_k(m.shader)) and m.shader.code.contains("filter_linear_mipmap,"):
			seen[_k(m.shader)] = true; out.append(str(n.get_path()).right(48))
	return out

const L454 := preload("res://scripts/level/load454/load454.gd")
## load454: _skip's test for one node (its walk up is load454's Up)
static func _skip_one(o: Node) -> bool:
	if o is CharacterBody3D or o is Label3D: return true
	var nm := String(o.name)
	for w in SKIP_NODE:
		if nm.contains(w): return true
	return false

static func _skip(n: Node, level: Node) -> bool:
	var o := n
	while o and o != level:
		if o is CharacterBody3D or o is Label3D: return true
		var nm := String(o.name)
		for w in SKIP_NODE:
			if nm.contains(w): return true
		o = o.get_parent()
	return false

## every non-screen sampler declared `filter_linear_mipmap` (no anisotropy) in this material's shader
static func _patch(sh: Shader) -> void:
	if sh == null or seen.has(_k(sh)): return
	seen[_k(sh)] = true
	var code := sh.code
	var lines := code.split("\n")
	var hit := 0
	for i in lines.size():
		var l: String = lines[i]
		if not l.strip_edges().begins_with("uniform sampler2D") or l.contains("hint_screen_texture") or l.contains("hint_depth_texture") or l.contains("hint_normal_roughness_texture"): continue
		if l.contains("filter_linear_mipmap_anisotropic") or not l.contains("filter_linear_mipmap"): continue
		lines[i] = l.replace("filter_linear_mipmap", "filter_linear_mipmap_anisotropic")
		hit += 1
	if hit == 0: return
	sh.code = "\n".join(lines)
	counts.shaders += 1; counts.samplers += hit
	if log_on: print("[aniso366] shader %s: %d samplers anisotropic" % [sh.resource_path if sh.resource_path != "" else "(copy)", hit])

static func _std(b: BaseMaterial3D, n: Node) -> void:
	var tex: Array = []
	for k in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "orm_texture", "detail_albedo", "detail_normal"]:
		var t = b.get(k)
		if t is Texture2D: tex.append(t)
	if tex.is_empty(): return
	var big := false
	for t: Texture2D in tex:
		if t.get_width() >= 16 and t.get_height() >= 8: big = true
	if not big: return          # 1-px gradient strips: nothing to sharpen
	if b.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		counts.std += 1
		if log_on: print("[aniso366] std anisotropic: %s" % str(n.get_path()).right(60))
