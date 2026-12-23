extends Node
## o896 probe (dev only): `--o896-probe[=seconds]` with `--lod500-log`. Which wide groups lod500 and zone585 took, and which they would
## still take at the end but left whole. Needs a real renderer (xvfb with `--draw309-pc --pop222-force`): headless keeps no instances.
## The picture is off, so a level runs through in a minute or two. `--o896-block=n`: from 20 s on the camera hides a piece of the n
## largest groups it can hide pieces of, for 40 s.
var t := 0.0
var secs := 120.0
var block := 0
var hidden: Array = []
var settled: Array = []       # what seat109 put on its floor (its own list)

func _ready() -> void:
	process_priority = -100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o896-probe="): secs = float(a.get_slice("=", 1))
		if a.begins_with("--o896-block="): block = int(a.get_slice("=", 1))

func _process(dt: float) -> void:
	t += dt; get_viewport().disable_3d = true
	var S := get_parent().get_node_or_null(^"Seat109")
	if S: settled = S._found
	if block > 0 and t > 20.0: _hide(); block = 0
	if t > 60.0 and not hidden.is_empty():
		for h in hidden: if is_instance_valid(h): h.visible = true
		hidden.clear(); print("[o896] pieces shown again at %.0f s" % t)
	if t < secs: return
	set_process(false)
	for name in ["Lod500", "Zone585"]:
		var P: Node = get_parent().get_node_or_null(name)
		if P == null: print("[o896] %s is not there" % name); continue
		var n := 0; var tris := 0
		for g: MultiMeshInstance3D in get_parent().find_children("*", "MultiMeshInstance3D", true, false):
			if not P._fits(g) or String(g.name).begins_with("Patch") or not P.left.has(g.get_instance_id()): continue
			var k: int = P._tris(g.multimesh.mesh) * g.multimesh.instance_count
			n += 1; tris += k
			print("[o896] %s whole: %s %d tris, camera handles %d, %s" % [name, get_parent().get_path_to(g), k, P._holders(g.multimesh).size(), P.left[g.get_instance_id()]])
		print("[o896] %s at %.0f s: taken %d groups, %d still whole (%d tris); done %s, waiting %d; %s" % [name, t, P.stats.groups, n, tris, P.done, P.later.size(), P.stats])
	_check_settled()
	get_tree().quit()

## the props seat109 moved are drawn where it put them (a group cut into patches is drawn by those)
func _check_settled() -> void:
	var all := 0; var lost := 0
	for r in settled:
		if r.k < 0 or not is_instance_valid(r.n): continue
		var g := r.n as MultiMeshInstance3D
		all += 1
		if g.multimesh.visible_instance_count != 0: continue
		var want := g.multimesh.get_instance_transform(r.k).origin
		var ok := false
		for c in g.get_children():
			if not (c is MultiMeshInstance3D and String(c.name).begins_with("Patch")): continue
			for i in c.multimesh.instance_count: ok = ok or c.multimesh.get_instance_transform(i).origin.distance_to(want) < 0.01
		if not ok:
			lost += 1
			print("[o896] not where seat109 put it: %s #%d, %.2f m off" % [get_parent().get_path_to(g), r.k, r.amt])
	print("[o896] seat109 moved %d grouped props, %d of them are not drawn there" % [all, lost])

func _hide() -> void:
	var c = get_parent().find_child("Cam254", true, false)
	var by := {}
	for e in c.handles:
		for it in e.inst: if not by.has(it[0]): by[it[0]] = e.h
	var all := by.keys(); all.sort_custom(func(a, b): return _size(a) > _size(b))
	for mm in all.slice(0, block): by[mm].visible = false; hidden.append(by[mm])
	print("[o896] pieces of %d groups hidden at %.0f s" % [hidden.size(), t])

func _size(mm: MultiMesh) -> int: return mm.instance_count * (mm.mesh.get_faces().size() / 3 if mm.mesh else 0)
