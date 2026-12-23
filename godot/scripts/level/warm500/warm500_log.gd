extends Node
## warm500's check (test-only): `--warm500-log[=<secs>]` lists every shader look that enters the game after play has begun, and who
## brought it. On the PC renderer a look (a material's switches, or a shader) is built when the first thing using it is created, drawn
## or not, so this scans the whole tree once a second, hidden things too, and not only what is in view (warm307_log.gd).
## Looks already there <secs> after Vesk has the controls (default 6) count as start-up. A row a look: time, look, node, owner.
## `--warm500-log-all` (o727): start-up ends when the warm-up's list is made, so what cutscenes and the first seconds of play bring is
## listed too, and 2D shaders and the switches of particle materials with it. Each row then also says which scene was playing.
const SKIP := ["render_priority", "resource_local_to_scene"]
## switches of a BaseMaterial3D that pick its shader (the engine's MaterialKey); numbers, colours and textures don't
const SW := ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "depth_test", "shading_mode", "diffuse_mode", "specular_mode",
	"disable_ambient_light", "disable_fog", "disable_specular_occlusion", "vertex_color_use_as_albedo", "vertex_color_is_srgb", "albedo_texture_force_srgb", "albedo_texture_msdf",
	"emission_enabled", "emission_operator", "emission_on_uv2", "normal_enabled", "bent_normal_enabled", "rim_enabled", "clearcoat_enabled", "anisotropy_enabled",
	"ao_enabled", "ao_on_uv2", "heightmap_enabled", "heightmap_deep_parallax", "heightmap_flip_texture", "subsurf_scatter_enabled", "subsurf_scatter_skin_mode",
	"subsurf_scatter_transmittance_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "detail_blend_mode", "detail_uv_layer", "uv1_triplanar", "uv1_world_triplanar",
	"uv2_triplanar", "uv2_world_triplanar", "texture_filter", "texture_repeat", "disable_receive_shadows", "shadow_to_opacity", "billboard_mode", "billboard_keep_scale",
	"grow", "fixed_size", "use_point_size", "use_particle_trails", "use_z_clip_scale", "use_fov_override", "proximity_fade_enabled", "distance_fade_mode", "alpha_antialiasing_mode", "stencil_mode",
	"orm_texture", "roughness_texture_channel"]      # (t890: the other channels are numbers to the shader, godot/tools/look_rid.gd)
var _t := 0.0
var _next := 0.0
var _lead := 6.0
var _known := {}
var _late: Array = []
var _on := false
var _all := OS.get_cmdline_user_args().has("--warm500-log-all")
var _silent := false
var _dump := ""           # `--warm500-dump=<dir>`: every shader's code to a file, <seconds in>_<n>.gdshader, for a bench without the level
var _ids := {}            # shader instance id -> first seen
var _texts := {}          # shader instance id -> hash of its text
var _digest := ""         # `--warm500-digest=<file>`: 28 s in, how many pieces draw with each look and each shader text (compare two runs)
var _codes := {}          # md5 of the code -> every shader object with that very code

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--warm500-log="): _lead = float(a.get_slice("=", 1))
		if a.begins_with("--warm500-digest="): _digest = a.get_slice("=", 1)
		if a.begins_with("--warm500-dump="): _dump = a.get_slice("=", 1); DirAccess.make_dir_recursive_absolute(_dump)
	get_tree().node_added.connect(_added)

func _process(dt: float) -> void:
	if not _on:
		if _all:
			var w := get_parent().get_node_or_null("Warm500") if get_parent() else null
			_age += 1
			if _age < 8 or w != null and is_instance_valid(w) and not w.is_queued_for_deletion(): _fresh.clear(); return
			_lead = -1.0; _silent = true; _walk(get_tree().root); _silent = false
			print("[warm500] LOG from here on, %d looks known" % _known.size())
		elif Game.player == null or Game.input_locked: return
		_on = true
	_t += dt
	if _t < _next: return
	_next = _t + 1.0
	_walk(get_tree().root)
	if _t > 28.0 and _digest != "": _write_digest(_digest); _digest = ""

var _age := 0
var _was := {}       # piece -> what it was drawn with at the last look
func _scene() -> String:
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	return "cutscene %s" % str(cs.get("playing") if cs else "") if Game.input_locked else "play"

func _look2d(n: CanvasItem) -> void:
	var m: Material = n.material
	if m == null: return
	var k := key(m) + " @2d"
	if _known.has(k): return
	_known[k] = _t
	if not _silent: _row(k, "2d", n)

func _row(k: String, kind: String, n: Node) -> void:
	var row := "%.1f s  %s  | %s %s | %s%s" % [_t, k, kind, n.name, _owner(n), " | %s | %s" % [_scene(), n.get_path()] if _all else ""]
	_late.append(row); print("[warm500] LATE ", row)

func _write_digest(path: String) -> void:
	var c := {}
	for n in get_parent().find_children("*", "GeometryInstance3D", true, false):
		for e in looks(n):
			var m: Material = e[0]
			var k: String = ("sh " + (m as ShaderMaterial).shader.code.md5_text() if m is ShaderMaterial and (m as ShaderMaterial).shader else key(m)) + " @" + str(e[1])
			c[k] = int(c.get(k, 0)) + 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	var ks := c.keys(); ks.sort()
	for k in ks: f.store_line("%d %s" % [c[k], k])

func _added(n: Node) -> void:
	if n is GeometryInstance3D or _all and n is CanvasItem: _fresh.append(n)
var _fresh: Array = []
func _physics_process(_dt: float) -> void:
	if not _on: return
	for n in _fresh:      # things that live less than a second
		if not is_instance_valid(n): continue
		if n is CanvasItem: _look2d(n)
		else: _look(n)
	_fresh.clear()

func _walk(n: Node) -> void:
	if n is GeometryInstance3D: _look(n)
	elif _all and n is CanvasItem: _look2d(n)
	for c in n.get_children(): _walk(c)

func _look(n: GeometryInstance3D) -> void:
	var kind := "multi" if n is MultiMeshInstance3D else ("cpup" if n is CPUParticles3D else ("gpup" if n is GPUParticles3D else "mesh"))
	var was: String = _was.get(n.get_instance_id(), "") if _all else ""
	if _all: _was[n.get_instance_id()] = ""
	for e in looks(n):
		var m: Material = e[0]
		while m != null:
			var k := key(m) + " @" + String(e[1])
			if m is ShaderMaterial and m.shader != null:
				var id: int = m.shader.get_instance_id()
				if not _ids.has(id):
					_ids[id] = _t
					if _dump != "": _save(m.shader, n)
					_codes.get_or_add(m.shader.code.md5_text(), []).append([_t, m.shader.resource_path if m.shader.resource_path != "" else "in code", _owner(n), m.shader.code.length()])
				var h: int = m.shader.code.hash()       # o631: a text rewritten later compiles again
				if _texts.get(id, h) != h and not _silent:
					if _dump != "": _save(m.shader, n)
					print("[warm500] REWRITTEN %.1f s  %s | %s" % [_t, k.left(150), _owner(n)])
				_texts[id] = h
			if _all: _was[n.get_instance_id()] += "%s #%d; " % [k, (m.shader.get_instance_id() if m is ShaderMaterial and m.shader else m.get_instance_id())]
			if not _known.has(k):
				_known[k] = _t
				if _all and not _silent and was != "": print("[warm500] BEFORE ", was.left(400))
				if _t > _lead and not _silent: _row(k, kind, n)
			m = m.next_pass

## [material, vertex layout] of everything `n` draws. The renderer builds a look once for each vertex layout it is used with.
static func looks(n: GeometryInstance3D) -> Array:
	var out: Array = []
	var meshes: Array = []
	if n is GPUParticles3D:
		if n.process_material: out.append([n.process_material, "-"])
		for i in n.draw_passes: meshes.append(n.get_draw_pass_mesh(i))
	elif n is MeshInstance3D or n is CPUParticles3D: meshes.append(n.mesh)
	elif n is MultiMeshInstance3D and n.multimesh: meshes.append(n.multimesh.mesh)
	for me in meshes:
		if me == null: continue
		for s in me.get_surface_count():
			var f := layout(me, s)
			if n.has_meta("g630_%d" % s): continue      # drawn with g630's own material, which it lists itself
			if n.material_overlay: out.append([n.material_overlay, f])
			var m: Material = n.material_override
			if m == null: m = n.get_active_material(s) if n is MeshInstance3D else me.surface_get_material(s)
			if m: out.append([m, f])
	return out

static func layout(me: Mesh, s: int) -> String: return load("res://scripts/level/o1021/o1021.gd").same(load("res://scripts/level/warm500/warm500.gd").layout(me, s))

static func key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh == null: return "shader none"
		return "shader " + (sh.resource_path if sh.resource_path != "" else "made in code " + sh.code.md5_text().left(8) + " " + sh.code.left(400).replace("\n", " ").left(120))
	if m is BaseMaterial3D:
		var out: Array = ["orm" if m is ORMMaterial3D else "std"]
		for s in SW:
			var v = m.get(s)
			if v is bool and v: out.append(s)
			elif v is int and v != 0: out.append("%s=%d" % [s, v])
			elif s == "orm_texture" and v != null: out.append(s)
		return " ".join(out)
	if m is ParticleProcessMaterial and OS.get_cmdline_user_args().has("--warm500-log-all"):
		var on: Array = ["particles"]
		for p in m.get_property_list():
			if not (p.usage & PROPERTY_USAGE_STORAGE) or p.name.begins_with("resource_") or p.name == "render_priority": continue
			var v = m.get(p.name)
			if v is Object: on.append(p.name)
			elif v is bool and v: on.append(p.name)
			elif v is int and v != 0 and p.hint == PROPERTY_HINT_ENUM: on.append("%s=%d" % [p.name, v])
		return " ".join(on)
	return m.get_class() + ((" %d" % (m as ParticleProcessMaterial).emission_shape) if m is ParticleProcessMaterial else "")

func _save(sh: Shader, n: Node) -> void:
	var f := FileAccess.open(_dump.path_join("%05.1f_%03d.gdshader" % [_t, _ids.size()]), FileAccess.WRITE)
	f.store_string("// %s | %s\n" % [sh.resource_path, _owner(n)] + sh.code)

func _owner(n: Node) -> String:
	var q := n
	while q != null:
		if q.get_script() and String((q.get_script() as Script).resource_path) != "": return (q.get_script() as Script).resource_path.get_file()
		q = q.get_parent()
	return "?"

func _exit_tree() -> void:
	print("[warm500] %d looks in all, %d came after the first %.0f s" % [_known.size(), _late.size(), _lead])
	var twins := 0
	for h in _codes:
		var l: Array = _codes[h]
		if l.size() > 1: twins += l.size() - 1; print("[warm500] SAME CODE x%d (%d letters, last at %.1f s) %s" % [l.size(), l[0][3], l[-1][0], str(l.slice(0, 6).map(func(r): return r[1] + " " + r[2]))])
	print("[warm500] %d shaders, %d with the very code of another" % [_ids.size(), twins])
