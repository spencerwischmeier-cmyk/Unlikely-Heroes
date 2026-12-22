extends Node
## `--ring559-check` (headless, --no-title --no-bots --no-cutscenes --no-capture --quality=pc): every ring, pad, token and stamp the side
## jobs and City Runs build is the finer shape, keeps its size, and still changes colour when a run starts. Exits 1 on FAIL.
var bad := 0
const NEW := ["ArrayMesh", "TorusMesh"]

func _ready() -> void: _run.call_deferred()

func _ok(what: String, pass_: bool, note := "") -> void:
	if not pass_: bad += 1
	print("[ring559-check] %s %s %s" % ["PASS" if pass_ else "FAIL", what, note])

func _gate(what: String, n: Node3D, r: float, lit: Material) -> void:
	var tube := n.get_child(0) as MeshInstance3D; var t := tube.mesh as TorusMesh
	_ok(what, t != null and t.rings == 96 and is_equal_approx(t.outer_radius, r) and is_equal_approx(t.inner_radius, r * 0.86) and tube.has_node("Ring559"), "r %.2f" % r)
	_ok(what + " colour", tube.material_override == lit)

func _run() -> void:
	await get_tree().create_timer(16.0).timeout
	var J: Node = Game.main.get_node("SideJobs"); var R: Node = Game.level.get_node_or_null("Roam496")
	var old := 0; var tris := 0
	for n in J.root.get_children():
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var me: Mesh = m.mesh
			if me is PrismMesh or (me is TorusMesh and me.rings < 56) or (me is CylinderMesh and me.height < 0.13 and me.top_radius > 0.5): old += 1; print("   left: ", me, " ", m.get_path())
			if me is ArrayMesh: tris += me.surface_get_array_len(0) / 3
	_ok("no plain ring, pad or stamp left", old == 0, "%d left" % old)
	print("[ring559-check] ArrayMesh triangles over all side-job pieces: ", tris)
	for id in J.pads:
		var b := (J.pads[id].face as MeshInstance3D).mesh.get_aabb()
		_ok("pad " + id, absf(b.size.x - 2.4) < 0.01 and absf(b.size.z - 2.4) < 0.01 and absf(b.end.y - 0.02) < 0.001, str(b.size))
	for i in J.rings.size(): _gate("sprint gate %d" % i, J.rings[i], J.lay.sprint.rings[i].r, J.mats.ring_dim)
	Game.player.set_physics_process(false)
	if R and R.J == null: R._build(); await get_tree().process_frame         # in play the pads come with free roam
	R.set_physics_process(false)                 # Vesk is not on the pad: keep it from calling the start false
	if R and R.J:
		for id in R.pads:
			var t := Time.get_ticks_usec(); R._start(id); t = Time.get_ticks_usec() - t
			await get_tree().process_frame
			for i in R.gates.size(): _gate("%s gate %d" % [id, i], R.gates[i].node, R.gates[i].r, J.mats.ring if i == 0 else J.mats.ring_dim)
			print("[ring559-check] %s start took %.1f ms" % [id, t / 1000.0])
			R._off(""); await get_tree().process_frame
	else: _ok("City Runs found", false)
	print("[ring559-check] ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	get_tree().quit(1 if bad else 0)
