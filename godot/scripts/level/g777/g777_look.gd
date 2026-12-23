extends Node
## Pictures and triangle cost for g777 (dev only, xvfb, with `--g777`): `--g777-look=<dir>`. First the triangles a view of each kind, off
## and on, from every checkpoint in four directions (as o740_census counts them). Then the game is paused and each kind gets the views from
## the checkpoints where the change should show most (nothing solid in front), each drawn off (a), on (b) and off again (c, the control). `--g777-only=02` = these kinds only. Printed after a view: the
## pixels that differ by more than 8 of 255 in any colour, off to on and off to off.
const G777 := preload("res://scripts/level/g777/g777.gd")
const PER := 3                # views a kind
const MULT := 2.0 * 0.767327 * 16.0 / 9.0
var dir := ""
var _t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g777-look="): dir = a.get_slice("=", 1)

func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	var o: Node = Game.level.get_node_or_null("G777") if Game.level else null
	if _t < 95.0 or o == null or not o.done: return
	set_process(false); _run(o)

## [triangles, the error in pixels at 1920 wide of the version picked] from `near` m, for one surface; `s` as the engine sees it, `real` as drawn
static func pick(su: Dictionary, near: float, s: float, real: float) -> Vector2:
	var vc := int(su.vertex_count); var r := Vector2((int(su.get("index_count", 0)) if int(su.get("index_count", 0)) > 0 else vc) / 3, 0)
	for l in su.get("lods", []):
		if near <= 0.0 or l.edge_length * s / (near * MULT) > 1.0 / 1920.0: break
		r = Vector2((l.index_data as PackedByteArray).size() / (2 if vc <= 65536 else 4) / 3, l.edge_length * real / (near * MULT) * 1920.0)
	return r

static func _out(planes: Array, c: Vector3, rad: float) -> bool:
	for p: Plane in planes: if p.distance_to(c) > rad: return true
	return false

func _swap(o: Node, on: bool) -> void:
	for id in o.taken: var g := instance_from_id(id) as MultiMeshInstance3D; if g: g.lod_bias = o.taken[id][2 if on else 1]

func _run(o: Node) -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var views := []
	for c in Game.level.checkpoints: for y in 4: views.append(Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), c.pos + Vector3(0, 2.6, 0)))
	var rows := []; var sums := {}
	for id in o.taken:
		var g := instance_from_id(id) as MultiMeshInstance3D; var e: Array = o.taken[id]
		if g == null or not g.is_visible_in_tree(): continue
		var su := []; for i in g.multimesh.mesh.get_surface_count(): su.append(RenderingServer.mesh_get_surface(g.multimesh.mesh.get_rid(), i))
		rows.append([g, e, su, g.global_transform * g.get_aabb(), G777.largest(g.multimesh)])
	var score := []; score.resize(G777.KINDS.size()); for i in score.size(): score[i] = []; sums[i] = [0.0, 0.0, 0.0]
	for v: Transform3D in views:
		cam.global_transform = v; var fr := cam.get_frustum(); var s := []; s.resize(score.size()); s.fill(0.0)
		for r in rows:
			var g: MultiMeshInstance3D = r[0]; var bb: AABB = r[3]; var k: int = r[1][0]
			if _out(fr, bb.get_center(), bb.size.length() * 0.5): continue
			if g.visibility_range_end > 0.0 and v.origin.distance_to(bb.get_center()) > g.visibility_range_end: continue
			var near := v.origin.clamp(bb.position, bb.end).distance_to(v.origin); var n := g.multimesh.instance_count
			for su in r[2]:
				var a := pick(su, near, r[1][1], r[4]); var b := pick(su, near, r[1][2], r[4])
				if g.cast_shadow != 3: sums[k][0] += a.x * n; sums[k][1] += b.x * n
				if a.x != b.x: sums[k][2] = maxf(sums[k][2], a.y); s[k] += (a.y - b.y) * n * pow(r[4] / maxf(near, 1.0), 2.0)
		for k in s.size(): if s[k] > 0.0: score[k].append([s[k] * _open(rows, k, v.origin, fr), v])
	var tot := [0.0, 0.0]
	for k in score.size():
		tot[0] += sums[k][0]; tot[1] += sums[k][1]
		print("[g777] %s: %.1f k -> %.1f k triangles a view; the far version was up to %.1f pixels off" % [G777.KINDS[k][0], sums[k][0] / 1000.0 / views.size(), sums[k][1] / 1000.0 / views.size(), sums[k][2]])
	print("[g777] all: %.1f k -> %.1f k triangles a view, %d views" % [tot[0] / 1000.0 / views.size(), tot[1] / 1000.0 / views.size(), views.size()])
	get_viewport().mesh_lod_threshold = get_tree().root.size.x / 1920.0      # far versions as at 1920 wide
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	cam.make_current(); get_viewport().disable_3d = false
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g777-only="): only = a.get_slice("=", 1)
	for k in score.size():
		if only != "" and not only.contains(str(k)): continue
		score[k].sort_custom(func(x, y): return x[0] > y[0]); var used := []
		for e in score[k]:
			var v: Transform3D = e[1]
			if used.size() >= PER: break
			if used.any(func(u): return u.distance_to(v.origin) < 12.0): continue
			used.append(v.origin); cam.global_transform = v; var pics := []; _swap(o, false)
			for n in 2: await RenderingServer.frame_post_draw      # (the first frames after a move still settle)
			for p in 3:
				_swap(o, p == 1)
				for n in 2: await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/k%d_%d%s.png" % [dir, k, used.size(), "abc"[p]]); pics.append(im.get_data())
			print("[g777] %s, view %d from %s yaw %.0f: %d pixels off to on, %d off to off, of %d" % [G777.KINDS[k][0], used.size(), v.origin.round(), rad_to_deg(v.basis.get_euler().y), _diff(pics[0], pics[1]), _diff(pics[0], pics[2]), pics[0].size() / 3])
	get_tree().quit()

## how much of a kind is in the open from here: the share of its copies in the picture (every 7th) with no solid thing in front
func _open(rows: Array, k: int, from: Vector3, fr: Array) -> float:
	var n := 0; var free := 0; var sp := get_viewport().world_3d.direct_space_state
	for r in rows:
		if r[1][0] != k: continue
		var g: MultiMeshInstance3D = r[0]
		for i in range(0, g.multimesh.instance_count, 7):
			var p: Vector3 = g.global_transform * g.multimesh.get_instance_transform(i).origin
			if _out(fr, p, 0.0): continue
			n += 1; var q := PhysicsRayQueryParameters3D.create(from, p.move_toward(from, r[4])); q.collision_mask = 0xFFFFFFFF
			if sp.intersect_ray(q).is_empty(): free += 1
	return float(free) / maxf(n, 1.0)

static func _diff(a: PackedByteArray, b: PackedByteArray) -> int:
	var d := 0
	for p in range(0, a.size(), 3): if maxi(absi(a[p] - b[p]), maxi(absi(a[p + 1] - b[p + 1]), absi(a[p + 2] - b[p + 2]))) > 8: d += 1
	return d
