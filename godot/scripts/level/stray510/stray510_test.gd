extends Node
## stray510 check (`--stray510-test`, headless, with `--no-title --no-bots --no-cutscenes`): each effect vfx76, air150 and
## light75 hung on a prop or an island is at that prop or island as it stands in the finished level.
const S := preload("res://scripts/level/stray510/stray510.gd")
var fails := 0

func _ok(good: bool, what: String) -> void:
	if not good: fails += 1
	print("[stray510-test] %s %s" % ["ok  " if good else "FAIL", what])

func _ready() -> void:
	for i in 3: await get_tree().process_frame
	var L: Node = Game.level
	var src := { steam = "vent_stack*", smoke = "chimney*", exhaust = "generator*", shimmer = "generator*", spark = "workbench*" }
	var isl := { mist = ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"], spray = ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"],
		leaf = [], petal = [], mote = ["junkyard", "plaza", "pier_a", "yard_row", "junk_heap", "depot", "berth", "yard_pen", "junk_raft"] }
	for nm in ["Vfx76", "Air150"]:
		var h: Node = L.get_node_or_null(nm)
		if h == null: continue
		var by := {}
		for e in h.em:
			if not by.has(e.kind): by[e.kind] = [0, []]
			by[e.kind][0] += 1
			var good := true
			if src.has(e.kind):
				good = L.find_children(src[e.kind], "Node3D", true, false).any(func(n): return n.global_position.distance_to(e.pos) < 5.0)
			elif isl.has(e.kind):
				var names: Array = isl[e.kind] if not isl[e.kind].is_empty() else L.islands.keys()
				good = names.any(func(k): return L.islands.has(k) and absf(e.pos.y - L.heights.get(k, 0.0)) < 18.0 \
					and (L.islands[k] as Rect2).grow(1.5).has_point(Vector2(e.pos.x, e.pos.z)))
			if not good: by[e.kind][1].append(e.pos.snapped(Vector3.ONE * 0.1))
		for k in by: _ok(by[k][1].is_empty(), "%s %s: %d placed, away from their source: %s" % [nm, k, by[k][0], by[k][1]])
	var lamps: Node = L.get_node_or_null("Light75Lamps")
	if lamps:
		for i in 2:
			var p: Vector3 = lamps.get_child(2 + i).global_position
			var r: Rect2 = L.islands[["tier2", "tier3"][i]]
			_ok(r.has_point(Vector2(p.x, p.z)), "lamp over %s at %s" % [["tier 2", "tier 3"][i], p])
	print("[stray510-test] %s (on=%s)" % ["ALL PASS" if fails == 0 else "%d FAILED" % fails, S.wanted()])
	get_tree().quit(0 if fails == 0 else 1)
