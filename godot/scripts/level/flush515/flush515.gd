extends RefCounted
## flush515 (`--no-flush515`, PC only): two faces of different paint built in exactly the same place inside one model fight for every
## pixel, so the overlap crawls with stripes as the camera moves (the Gizmart kiosk's roof, market house corners and skirtings, dock
## warehouse ledges, awnings, the lobber's muzzle). zfight240 finds whole pieces that lie on each other, not faces within a piece.
## The bigger part's face is sunk 1 to 2.5 mm so the trim on it always wins; outlines, colours, triangles and distance levels stay.
## Which corners move, and how far, is worked out ahead of time (flush515_bake.gd). A model that has changed since is left as imported.
## The baked file sits in models/citizens/looks because web/build.sh already leaves that folder out.
const FILE := "res://models/citizens/looks/flush515.res"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-flush515") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the old ones back

static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0; var swap := 0
	preload("res://scripts/level/hoop502/hoop502.gd").warm()     # it checks its models as imported, so it goes first
	_keep.append(null)
	if not ResourceLoader.exists(FILE): return
	var all: Dictionary = load(FILE).get_meta("models")
	for k: String in all:
		var ms := meshes_of(k); var ok := not ms.is_empty()
		var t1 := Time.get_ticks_usec()
		for i: int in all[k]:
			if i < ms.size() and ms[i] != null and sink(ms[i], all[k][i]): _keep.append(ms[i])
			else: ok = false
		if ok: done += 1
		swap += Time.get_ticks_usec() - t1
	if OS.get_cmdline_user_args().has("--flush515-log"):
		print("[flush515] %d of %d models: %.1f ms with loading, %.1f ms moving corners" % [done, all.size(), (Time.get_ticks_usec() - t0) / 1000.0, swap / 1000.0])

## the model's meshes in scene order
static func meshes_of(k: String) -> Array:
	var p := "res://models/%s.glb" % k
	if not ResourceLoader.exists(p): return []
	var n := (load(p) as PackedScene).instantiate(); var out := []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): out.append(mi.mesh as ArrayMesh)
	n.free()
	return out

static func print_of(s: Dictionary) -> int: return hash([s.vertex_count, s.format, hash(s.index_data)])

## rows: surface -> [print, corner numbers, how far each one moves]. Points come first in the vertex data: 3 floats each, or
## 4 shorts across the surface's box when the importer packed them.
static func sink(m: ArrayMesh, rows: Dictionary) -> bool:
	var ss: Array = m.get("_surfaces")
	for i: int in rows:
		if i >= ss.size() or print_of(ss[i]) != int(rows[i][0]): return false
	for i: int in rows:
		var s: Dictionary = ss[i]; var d: PackedByteArray = s.vertex_data
		var ix: PackedInt32Array = rows[i][1]; var by: PackedVector3Array = rows[i][2]
		if int(s.format) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES:
			var e: Vector3 = s.aabb.size
			for j in ix.size():
				for a in 3:
					if e[a] < 1e-6: continue
					var o := ix[j] * 8 + a * 2
					d.encode_u16(o, clampi(d.decode_u16(o) + roundi(by[j][a] / e[a] * 65535.0), 0, 65535))
		else:
			for j in ix.size():
				for a in 3: d.encode_float(ix[j] * 12 + a * 4, d.decode_float(ix[j] * 12 + a * 4) + by[j][a])
		s.vertex_data = d
	m.shadow_mesh = null
	m.set("_surfaces", ss)
	return true
