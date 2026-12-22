extends RefCounted
## lod511 (2026-12-22): far versions for props whose parts are joined in code: the knocked-over things (layout/chaos.gd mesh_of) and
## the kits of the routes, docks, yard, mast (routes_look.gd kit) and market (market_look.gd kit). `--no-lod511` = off. PC only.
## A model file gets simpler versions for far away when it is imported; a mesh made in code has none and is drawn in full at
## 100 m. These props now have them too, made once while the level is built by the engine's own simplifier, and picked by the
## same rule (an error under the player's detail setting, 1 pixel on High). Up close nothing changes.
## A version that has lost more than a tenth of the surface is left out, and all after it: that is how thin parts (handles,
## rails, bent bars) disappear, and it happens before the pixel rule notices.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-lod511")
static var KEEP := _keep()    # of each surface's area (`--lod511-keep=0.9` to compare, dev only)
const MIN_TRIS := 200         # a mesh lighter than this isn't worth it
static var made := {}          # instance ids of the meshes that got versions (for the checks)
static var stats := { meshes = 0, ms = 0.0 }

static func _keep() -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lod511-keep="): return float(a.get_slice("=", 1))
	return 0.95

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

## gives `m` far versions and returns it: the same object, filled again
static func far(m: ArrayMesh) -> ArrayMesh:
	if not on() or m == null or m.get_blend_shape_count() > 0: return m
	var t0 := Time.get_ticks_usec()
	var tris := 0
	var arrs: Array = []
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: return m
		var a := m.surface_get_arrays(i)
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES]: if a[c] != null: return m
		if a[Mesh.ARRAY_INDEX] == null:
			var s := SurfaceTool.new(); s.create_from_arrays(a); s.index(); a = s.commit_to_arrays()
		tris += a[Mesh.ARRAY_INDEX].size() / 3
		arrs.append(a); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	if tris < MIN_TRIS: return m
	im.generate_lods(60.0, 25.0, [])
	var put: Array = []; var any := false          # per surface: arrays, far versions, material, name, flags
	for i in arrs.size():
		var a: Array = im.get_surface_arrays(i)
		var full := area(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
		var lods := {}
		for l in im.get_surface_lod_count(i):
			var ix := im.get_surface_lod_indices(i, l)
			if area(a[Mesh.ARRAY_VERTEX], ix) < full * KEEP: break
			lods[im.get_surface_lod_size(i, l)] = ix; any = true
		put.append([a, lods, m.surface_get_material(i), m.surface_get_name(i), m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES])
	if any:           # into the same mesh: draw506 knows a kit by the mesh it made
		m.clear_surfaces()
		for p in put:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p[0], [], p[1], p[4])
			var k := m.get_surface_count() - 1
			m.surface_set_material(k, p[2])
			if p[3] != "": m.surface_set_name(k, p[3])
		made[m.get_instance_id()] = true
	stats.meshes += 1; stats.ms += (Time.get_ticks_usec() - t0) / 1000.0
	return m

static func area(v: PackedVector3Array, ix: PackedInt32Array) -> float:
	var s := 0.0
	for k in range(0, ix.size(), 3): s += (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length()
	return s * 0.5
