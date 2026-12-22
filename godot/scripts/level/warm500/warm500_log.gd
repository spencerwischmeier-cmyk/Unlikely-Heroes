extends Node
## warm500's check (test-only): `--warm500-log[=<secs>]` lists every shader look that enters the game after play has begun, and who
## brought it. On the PC renderer a look (a material's switches, or a shader) is built when the first thing using it is created, drawn
## or not, so this scans the whole tree once a second, hidden things too, and not only what is in view (warm307_log.gd).
## Looks already there <secs> after Vesk has the controls (default 6) count as start-up. A row a look: time, look, node, owner.
const SKIP := ["render_priority", "resource_local_to_scene"]
## switches of a BaseMaterial3D that pick its shader (the engine's MaterialKey); numbers, colours and textures don't
const SW := ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "depth_test", "shading_mode", "diffuse_mode", "specular_mode",
	"disable_ambient_light", "disable_fog", "disable_specular_occlusion", "vertex_color_use_as_albedo", "vertex_color_is_srgb", "albedo_texture_force_srgb", "albedo_texture_msdf",
	"emission_enabled", "emission_operator", "emission_on_uv2", "normal_enabled", "bent_normal_enabled", "rim_enabled", "clearcoat_enabled", "anisotropy_enabled",
	"ao_enabled", "ao_on_uv2", "heightmap_enabled", "heightmap_deep_parallax", "heightmap_flip_texture", "subsurf_scatter_enabled", "subsurf_scatter_skin_mode",
	"subsurf_scatter_transmittance_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "detail_blend_mode", "detail_uv_layer", "uv1_triplanar", "uv1_world_triplanar",
	"uv2_triplanar", "uv2_world_triplanar", "texture_filter", "texture_repeat", "disable_receive_shadows", "shadow_to_opacity", "billboard_mode", "billboard_keep_scale",
	"grow", "fixed_size", "use_point_size", "use_particle_trails", "use_z_clip_scale", "use_fov_override", "proximity_fade_enabled", "distance_fade_mode", "alpha_antialiasing_mode", "stencil_mode",
	"orm_texture", "metallic_texture_channel", "roughness_texture_channel", "ao_texture_channel", "refraction_texture_channel"]
var _t := 0.0
var _next := 0.0
var _lead := 6.0
var _known := {}
var _late: Array = []
var _on := false
var _dump := ""           # `--warm500-dump=<dir>`: every shader's code to a file, <seconds in>_<n>.gdshader, for a bench without the level
var _ids := {}            # shader instance id -> first seen
var _digest := ""         # `--warm500-digest=<file>`: 28 s in, how many pieces draw with each look and each shader text (compare two runs)
var _mats := ""
var _codes := {}          # md5 of the code -> every shader object with that very code

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--warm500-log="): _lead = float(a.get_slice("=", 1))
		if a.begins_with("--warm500-digest="): _digest = a.get_slice("=", 1)
		if a.begins_with("--warm500-mats="): _mats = a.get_slice("=", 1)
		if a.begins_with("--warm500-dump="): _dump = a.get_slice("=", 1); DirAccess.make_dir_recursive_absolute(_dump)
	get_tree().node_added.connect(_added)

func _process(dt: float) -> void:
	if not _on:
		if Game.player == null or Game.input_locked: return
		_on = true
	_t += dt
	if _t < _next: return
	_next = _t + 1.0
	_walk(get_tree().root)
	if _t > 28.0 and _digest != "":
		_write_digest(_digest); _digest = ""
		if _mats != "": _write_mats(_mats)

func _write_digest(path: String) -> void:
	print("[warm500] %d shaders with %d texts at %.0f s" % [_ids.size(), _codes.size(), _t])
	var c := {}
	for n in get_parent().find_children("*", "GeometryInstance3D", true, false):
		for e in looks(n):
			var m: Material = e[0]
			var k: String = ("sh " + (m as ShaderMaterial).shader.code.md5_text() if m is ShaderMaterial and (m as ShaderMaterial).shader else key(m)) + " @" + str(e[1])
			c[k] = int(c.get(k, 0)) + 1
	var tiny := {}        # tri502 reads a texture of 4 px or less as one flat colour: is there one with a picture on it?
	var tri := 0
	for n in get_parent().find_children("*", "GeometryInstance3D", true, false):
		for e in looks(n):
			var b := e[0] as BaseMaterial3D
			if b == null or tiny.has(b) or not (b.uv1_triplanar or b.uv2_triplanar): continue
			tiny[b] = ""; tri += 1
			for i in BaseMaterial3D.TEXTURE_MAX:
				var tx := b.get_texture(i)
				if tx != null and tx.get_width() <= 4: tiny[b] = "%s %d: %s %dx%d" % [n.name, i, tx.resource_path, tx.get_width(), tx.get_height()]; print("[warm500] tiny triplanar texture: ", tiny[b])
	print("[warm500] %d triplanar materials looked at for tiny textures" % tri)
	var f := FileAccess.open(path, FileAccess.WRITE)
	var ks := c.keys(); ks.sort()
	for k in ks: f.store_line("%d %s" % [c[k], k])

## `--warm500-mats=<dir>` (with `--warm500-digest=`): the most used material of each look, saved whole, with how many pieces draw it (index.txt)
func _write_mats(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var by := {}
	for n in get_parent().find_children("*", "GeometryInstance3D", true, false):
		for e in looks(n):
			var m: Material = e[0]
			var k: String = "sh " + (m as ShaderMaterial).shader.code.md5_text() if m is ShaderMaterial and (m as ShaderMaterial).shader else key(m)
			var d: Dictionary = by.get_or_add(k, {})
			d[m.get_instance_id()] = int(d.get(m.get_instance_id(), 0)) + 1
	var f := FileAccess.open(dir.path_join("index.txt"), FileAccess.WRITE)
	var i := 0
	for k in by:
		var best := 0; var tot := 0
		for id in by[k]:
			tot += by[k][id]
			if best == 0 or by[k][id] > by[k][best]: best = id
		var m := instance_from_id(best) as Material
		var err := ResourceSaver.save(m, dir.path_join("%03d.tres" % i))
		var src: String = (m as ShaderMaterial).shader.resource_path if m is ShaderMaterial else ""
		f.store_line("%03d|%d|%d|%d|%s|%s" % [i, tot, by[k].size(), err, src, (k + " " + (m as ShaderMaterial).shader.code.left(300).replace("\n", " ").left(160)) if m is ShaderMaterial else k]); i += 1

func _added(n: Node) -> void:
	if n is GeometryInstance3D: _fresh.append(n)
var _fresh: Array = []
func _physics_process(_dt: float) -> void:
	for n in _fresh: if is_instance_valid(n): _look(n)      # things that live less than a second
	_fresh.clear()

func _walk(n: Node) -> void:
	if n is GeometryInstance3D: _look(n)
	for c in n.get_children(): _walk(c)

func _look(n: GeometryInstance3D) -> void:
	var kind := "multi" if n is MultiMeshInstance3D else ("cpup" if n is CPUParticles3D else ("gpup" if n is GPUParticles3D else "mesh"))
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
			if not _known.has(k):
				_known[k] = _t
				if _t > _lead:
					var row := "%.1f s  %s  | %s %s | %s" % [_t, k, kind, n.name, _owner(n)]
					_late.append(row); print("[warm500] LATE ", row)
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
			if n.material_overlay: out.append([n.material_overlay, f])
			var m: Material = n.material_override
			if m == null: m = n.get_active_material(s) if n is MeshInstance3D else me.surface_get_material(s)
			if m: out.append([m, f])
	return out

static func layout(me: Mesh, s: int) -> String: return load("res://scripts/level/warm500/warm500.gd").layout(me, s)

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
