extends Node
## mem319 logger (`--mem319-log=<s>[,<s>...]`: snapshots at those seconds of game time; `--mem319-wait-frames=N` instead
## takes one snapshot N frames after the level is up (for slow software-GL runs); `--mem319-quit` quits after the last;
## `--mem319-top=N` (default 30)). Each snapshot prints:
##   - process RSS (/proc/self/status), Godot static memory, and the renderer's texture / buffer / video memory
##   - resources reachable from the scene tree and the audio caches, by type, with estimated bytes:
##     textures (width x height x format, mipmaps), meshes (vertex and index arrays), multimesh buffers, materials,
##     shaders, audio streams (their stored data), physics shapes (trimesh / convex data), scripts
##   - the top N single resources, and duplicates: the same resource path loaded twice, and textures / meshes with the
##     same size and content key held by different objects
var marks: Array = []
var wf := 0
var quit := false
var top := 30
var t := 0.0
var frames := 0
var done := 0
var boss_at := -1.0     # --mem319-boss=<s>: one more snapshot s seconds after the Crane Bot shows up
var boss_seen := -1.0
const S294 := preload("res://scripts/level/spike294/spike294.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mem319-log="):
			for x in a.substr(13).split(","): marks.append(float(x))
		if a.begins_with("--mem319-wait-frames="): wf = int(a.substr(21))
		if a == "--mem319-quit": quit = true
		if a.begins_with("--mem319-top="): top = int(a.substr(13))
		if a.begins_with("--mem319-boss="): boss_at = float(a.substr(14))
	marks.sort()

func _process(dt: float) -> void:
	t += dt; frames += 1
	if wf > 0:
		if frames == wf: snapshot("frame %d" % wf); if quit: get_tree().quit()
		return
	if boss_at >= 0.0:
		if boss_seen < 0.0 and get_tree().get_first_node_in_group("boss") != null: boss_seen = t; print("[mem319] boss up at %.0f s" % t)
		if boss_seen >= 0.0 and t >= boss_seen + boss_at:
			snapshot("boss +%.0f s (t %.0f s)" % [boss_at, t]); boss_at = -1.0
			if quit and done >= marks.size(): get_tree().quit()
	if done < marks.size() and t >= marks[done]:
		snapshot("t %.0f s" % t); done += 1
		if done >= marks.size() and quit and boss_at < 0.0: get_tree().quit()

static func rss_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null: return 0.0
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"): return float(l.split(":")[1].strip_edges().split(" ")[0]) / 1024.0
	return 0.0

const FMT_BPP := {Image.FORMAT_L8: 1.0, Image.FORMAT_LA8: 2.0, Image.FORMAT_R8: 1.0, Image.FORMAT_RG8: 2.0, Image.FORMAT_RGB8: 3.0,
	Image.FORMAT_RGBA8: 4.0, Image.FORMAT_RGBAH: 8.0, Image.FORMAT_RGBAF: 16.0, Image.FORMAT_RH: 2.0, Image.FORMAT_RF: 4.0,
	Image.FORMAT_DXT1: 0.5, Image.FORMAT_DXT3: 1.0, Image.FORMAT_DXT5: 1.0, Image.FORMAT_RGTC_R: 0.5, Image.FORMAT_RGTC_RG: 1.0,
	Image.FORMAT_BPTC_RGBA: 1.0, Image.FORMAT_ETC2_RGB8: 0.5, Image.FORMAT_ETC2_RGBA8: 1.0, Image.FORMAT_ASTC_4x4: 1.0}

var seen := {}
var by_type := {}      # type -> [count, bytes]
var items: Array = []  # [bytes, type, name]
var keys := {}         # content key -> [ids]
var owners := {}       # resource id -> first node (script) that held it
var cur := ""

func _add(r: Resource, kind: String, bytes: float, name: String, key := "") -> void:
	var e: Array = by_type.get(kind, [0, 0.0]); e[0] += 1; e[1] += bytes; by_type[kind] = e
	items.append([bytes, kind, name])
	if key != "":
		var l: Array = keys.get(key, []); l.append(r.get_instance_id()); keys[key] = l

func _res(r, depth := 0) -> void:
	if r == null or not (r is Resource) or depth > 6: return
	var id: int = r.get_instance_id()
	if seen.has(id): return
	seen[id] = true
	owners[id] = cur
	var nm: String = r.resource_path if r.resource_path != "" else ("%s#%d" % [r.get_class(), id])
	if r is Texture2D:
		var tx := r as Texture2D
		var bpp := 4.0
		var fmt := -1
		if r is ImageTexture or r is CompressedTexture2D or r is PortableCompressedTexture2D:
			var img: Image = null
			if r is ImageTexture: img = (r as ImageTexture).get_image()
			if img: fmt = img.get_format(); bpp = FMT_BPP.get(fmt, 4.0)
			elif r is CompressedTexture2D: bpp = 1.0 if (r as CompressedTexture2D).get_format() in [Image.FORMAT_DXT5, Image.FORMAT_BPTC_RGBA, Image.FORMAT_DXT1] else FMT_BPP.get((r as CompressedTexture2D).get_format(), 4.0)
		var b := tx.get_width() * tx.get_height() * bpp * 1.33
		_add(r, "texture", b, "%s %dx%d" % [nm, tx.get_width(), tx.get_height()], "tex %d %d %s" % [tx.get_width(), tx.get_height(), nm if r.resource_path != "" else ""])
		return
	if r is Mesh:
		var m := r as Mesh
		var b := 0.0; var v := 0
		for s in m.get_surface_count():
			if m is ArrayMesh:
				var n := (m as ArrayMesh).surface_get_array_len(s); v += n
				b += n * 32.0 + (m as ArrayMesh).surface_get_array_index_len(s) * 4.0
			var mat := m.surface_get_material(s)
			if mat: _res(mat, depth + 1)
		if m is PrimitiveMesh: b = 2000.0
		_add(r, "mesh", b, "%s (%d verts)" % [nm, v], ("mesh %d %d %s" % [v, m.get_surface_count(), m.get_aabb()]) if v > 0 else "")
		return
	if r is MultiMesh:
		var mm := r as MultiMesh
		_add(r, "multimesh buffer", mm.instance_count * 48.0 + (mm.instance_count * 16.0 if mm.use_colors else 0.0) + (mm.instance_count * 16.0 if mm.use_custom_data else 0.0), "%s x%d" % [nm, mm.instance_count])
		_res(mm.mesh, depth + 1)
		return
	if r is AudioStream:
		var b := 0.0
		if r is AudioStreamWAV: b = (r as AudioStreamWAV).data.size()
		elif r.get("data") is PackedByteArray: b = (r.get("data") as PackedByteArray).size()
		elif r is AudioStreamOggVorbis and (r as AudioStreamOggVorbis).packet_sequence: b = 0.0   # packets: counted below by path size
		if b == 0.0 and r.resource_path != "": b = FileAccess.get_file_as_bytes(r.resource_path).size() if FileAccess.file_exists(r.resource_path) else 0.0
		_add(r, "audio stream", b, "%s %s" % [nm, r.get_class()], "aud %s" % nm if r.resource_path != "" else "")
		return
	if r is Shape3D:
		var b := 200.0
		if r is ConcavePolygonShape3D: b = (r as ConcavePolygonShape3D).get_faces().size() * 12.0 * 2.0
		elif r is ConvexPolygonShape3D: b = (r as ConvexPolygonShape3D).points.size() * 12.0 * 2.0
		elif r is HeightMapShape3D: b = (r as HeightMapShape3D).map_data.size() * 4.0
		_add(r, "physics shape", b, nm)
		return
	if r is Shader:
		_add(r, "shader", (r as Shader).code.length() * 1.0 + 20000.0, nm)   # (plus compiled variants, not visible here)
		return
	if r is Material:
		_add(r, "material", 1500.0, nm)
		if r is ShaderMaterial:
			var sm := r as ShaderMaterial
			_res(sm.shader, depth + 1)
			if sm.shader:
				for u in sm.shader.get_shader_uniform_list():
					var v = sm.get_shader_parameter(u.name)
					if v is Resource: _res(v, depth + 1)
		elif r is BaseMaterial3D:
			for p in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "emission_texture", "ao_texture", "orm_texture", "detail_albedo", "detail_normal", "heightmap_texture"]:
				var v = r.get(p)
				if v is Resource: _res(v, depth + 1)
		if r.get("next_pass"): _res(r.next_pass, depth + 1)
		return
	if r is Script:
		_add(r, "script", (r as Script).source_code.length() * 3.0, nm)
		return
	if r is PackedScene:
		_add(r, "packed scene", 0.0, nm)
		return

func _node(n: Node) -> void:
	cur = "%s %s" % [n.name, (n.get_script() as Script).resource_path.get_file() if n.get_script() else n.get_class()]
	if n is MeshInstance3D:
		_res((n as MeshInstance3D).mesh)
		for s in (n as MeshInstance3D).get_surface_override_material_count(): _res((n as MeshInstance3D).get_surface_override_material(s))
	if n is GeometryInstance3D:
		_res((n as GeometryInstance3D).material_override); _res((n as GeometryInstance3D).material_overlay)
	if n is MultiMeshInstance3D: _res((n as MultiMeshInstance3D).multimesh)
	if n is GPUParticles3D:
		_res((n as GPUParticles3D).process_material)
		for i in (n as GPUParticles3D).draw_passes: _res((n as GPUParticles3D).get_draw_pass_mesh(i))
	if n is CPUParticles3D: _res((n as CPUParticles3D).mesh)
	if n is Sprite3D or n is Decal or n is Label3D:
		for p in ["texture", "texture_albedo", "texture_normal", "texture_emission", "font"]:
			var v = n.get(p)
			if v is Resource: _res(v)
	if n is CollisionShape3D: _res((n as CollisionShape3D).shape)
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D: _res(n.get("stream"))
	if n is TextureRect or n is Sprite2D: _res(n.get("texture"))
	if n.get_script(): _res(n.get_script())
	# scripts' own variables: caches of streams / meshes / materials held in arrays and dictionaries
	if n.get_script():
		for p in n.get_property_list():
			if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			_val(n.get(p.name), 0)

func _val(v, d: int) -> void:
	if d > 3: return
	if typeof(v) == TYPE_OBJECT:
		if is_instance_valid(v) and v is Resource: _res(v)
		return
	if false: pass
	elif v is Array:
		for x in v: _val(x, d + 1)
	elif v is Dictionary:
		for k in v: _val(v[k], d + 1)

func snapshot(label: String) -> void:
	seen.clear(); by_type.clear(); items.clear(); keys.clear(); owners.clear()
	var t0 := Time.get_ticks_msec()
	for n in get_tree().root.find_children("*", "Node", true, false): _node(n)
	# static caches: spike294 holds every prewarmed resource by path
	cur = "spike294._held"
	for k in S294._held: _res(S294._held[k])
	print("[mem319] SNAP %s: RSS %.0f MB, static %.0f MB (peak %.0f), objects %d, resources %d, nodes %d; renderer textures %.0f MB, buffers %.0f MB, video %.0f MB (census %d ms)" % [
		label, rss_mb(), OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Time.get_ticks_msec() - t0])
	var ks := by_type.keys(); ks.sort_custom(func(a, b): return by_type[a][1] > by_type[b][1])
	for k in ks: print("[mem319]   %-17s %6d  %8.1f MB" % [k, by_type[k][0], by_type[k][1] / 1048576.0])
	items.sort_custom(func(a, b): return a[0] > b[0])
	for it in items.slice(0, top): print("[mem319]   top %8.2f MB  %-15s %s" % [it[0] / 1048576.0, it[1], it[2]])
	var dups := 0; var dup_b := 0.0
	var dl: Array = []
	for k in keys:
		var l: Array = keys[k]
		if l.size() < 2: continue
		dups += l.size() - 1
		var one: Resource = instance_from_id(l[0])
		var b := 0.0
		for it in items: if it[2].begins_with(one.resource_path if one.resource_path != "" else "%s#%d" % [one.get_class(), l[0]]): b = it[0]; break
		dup_b += b * (l.size() - 1)
		var who := {}
		for i in l: who[owners.get(i, "?")] = true
		dl.append([b * (l.size() - 1), l.size(), "%s  <- %s" % [k, ", ".join(who.keys().slice(0, 4))]])
	dl.sort_custom(func(a, b): return a[0] > b[0])
	print("[mem319]   duplicates: %d extra copies, ~%.1f MB" % [dups, dup_b / 1048576.0])
	for d in dl.slice(0, 15): print("[mem319]   dup %6.2f MB x%d  %s" % [d[0] / 1048576.0, d[1], String(d[2]).left(220)])
