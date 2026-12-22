extends Node3D
## rail497 (2026-12-22, `--no-rail497` leaves it out): the amber halo on the starts of the rails that unlock later.
## zz_wayfind.gd stands a soft amber halo on every rail's boarding end (and every swing hook) so it reads from across a gap,
## but it skips a rail that is locked while the level is built and never comes back to it: the first Docks line, the Gardens
## Express and the dish rail down to the Crane Yard stayed without one after they opened. These get the same halo, shown
## only while the rail is open: a locked rail (red line, bar down) has none, so open or shut also reads without the hue.
## Report: /mnt/project-files/manager/rail497/report.md.

const EVERY := 0.3      # s between looks at the locks
var L: Node
var halos: Array = []   # [rail index, halo]
var _t := 0.0

static func build(level: Node) -> void:
	if OS.get_cmdline_user_args().has("--no-rail497"): return
	var cues: Node = level.get_node_or_null("WayfindCues")
	if cues == null: return
	var n: Node3D = new(); n.name = "Rail497"; n.L = level
	level.add_child(n)
	n._stand(cues)

## one of the halos that stands on a rail start already, copied to each start that has none
func _stand(cues: Node) -> void:
	var made: Array = []
	for c in cues.get_children():
		if c is MeshInstance3D and c.mesh is QuadMesh: made.append(c)
	var like: MeshInstance3D = null
	var bare: Array = []
	for i in L.rails.size():
		var at := _start(L.rails[i])
		var has := false
		for c: MeshInstance3D in made:
			if c.position.distance_to(at) < 0.1: has = true; like = c; break
		if not has: bare.append(i)
	if like == null: return
	for i in bare:
		var h: MeshInstance3D = like.duplicate()
		h.position = _start(L.rails[i]); h.visible = not L.rails[i].locked
		add_child(h); halos.append([i, h])

func _start(r: Dictionary) -> Vector3:
	return (r.path as Node3D).global_transform * (r.curve as Curve3D).get_point_position(0) + Vector3(0, 0.1, 0)

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = EVERY
	for h in halos: (h[1] as Node3D).visible = not L.rails[h[0]].locked
