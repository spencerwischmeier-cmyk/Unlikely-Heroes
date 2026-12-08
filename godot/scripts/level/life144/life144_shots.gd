extends Node
## Stills for life144 (--life144-shots=<prefix>): Vesk is put near each moving thing, a free camera looks at it, and two frames a
## third of a second apart are saved (<prefix>_<name>_a.png / _b.png). Dev helper. `--life144-only=<name>` takes just one.
var prefix := ""
var D
var spots: Array = []   # [name, target, camera position]
var _cam: Camera3D
var _i := -1
var _f := 0
const WAIT := 150

func _first_mm(root: Node, pat: String) -> Transform3D:
	for m in root.find_children(pat, "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (m as MultiMeshInstance3D).multimesh
		if mm and mm.instance_count > 0:
			return (m as Node3D).global_transform * mm.get_instance_transform(0)
	return Transform3D.IDENTITY

func _ready() -> void:
	process_priority = 900
	var L: Node = D.L
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life144-only="): only = a.substr(15)
	if D.banners.size() > 0:
		var best: Node3D = D.banners[0].n
		for it in D.banners:
			if (it.n as Node3D).global_position.y < best.global_position.y: best = it.n
		var bz: Vector3 = best.global_transform.basis.z
		var bx: Vector3 = best.global_transform.basis.x
		spots.append(["banner", best.global_position + Vector3(0, -1.0, 0), best.global_position + bz * 4.5 + bx * 1.5 + Vector3(0, -0.6, 0)])
	var tests := [["awning", "*mk_awning*", Vector3(0.0, 1.0, 5.0), Vector3(0, 2.8, 0.6)], ["stall", "*mk_stall_cloth*", Vector3(0.0, 0.8, 6.0), Vector3(0, 2.6, 0.2)],
		["petals", "MM_petal*", Vector3(0.0, 1.5, 2.2), Vector3.ZERO], ["netrack", "*dk_net_rack*", Vector3(0.0, 0.8, 5.0), Vector3(0, 1.4, 0)],
		["rtflowers", "*rt_flowers_a*", Vector3(0.0, 1.0, 3.5), Vector3(0, 0.9, 0)], ["pylonflag", "*rt_pylon_head*", Vector3(1.0, 0.5, 4.0), Vector3(0.3, 1.4, 0)]]
	for t in tests:
		var xf: Transform3D = _first_mm(L, t[1])
		if xf == Transform3D.IDENTITY: continue
		var bs := xf.basis.orthonormalized()
		spots.append([t[0], xf.origin + bs * (t[3] as Vector3), xf.origin + bs * (t[2] as Vector3)])
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var m = (mi as MeshInstance3D).material_override
		if m is ShaderMaterial and m.get_shader_parameter("mode") == 5.0 and (mi as MeshInstance3D).mesh:
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).mesh.get_aabb()
			var c := ab.get_center()
			spots.append(["bunting", c, c + Vector3(4.0, 0.5, 4.0)]); break
	print("[life144-shots] spots: ", spots.map(func(x): return x[0]))
	if only != "":
		var keep := []
		for s in spots: if s[0] == only: keep.append(s)
		spots = keep

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or spots.is_empty(): return
	_f += 1
	if _i < 0 or _f > WAIT + 30:
		_i += 1; _f = 0
		if _i >= spots.size():
			get_tree().quit(); return
		var s: Array = spots[_i]
		var tgt: Vector3 = s[1]
		game.player.global_position = (s[2] as Vector3) + Vector3(0, -2.0, -6.0); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 50.0; get_tree().root.add_child(_cam)
		_cam.global_position = s[2]
		_cam.look_at(tgt, Vector3.UP)
		_cam.make_current()
		return
	if _cam: _cam.make_current()
	if _f == WAIT or _f == WAIT + 12:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, spots[_i][0], "a" if _f == WAIT else "b"])
