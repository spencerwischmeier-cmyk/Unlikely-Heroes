extends Node
## `--lens573-test`: for every block cam146 can hide and every prop cam92 can, take the pieces that would go with it and look, over all
## dressing pieces, for a small one left standing on one that goes. None may be left (with `--no-lens573` some must be, or the test sees nothing).
const L272 := preload("res://scripts/level/look272/look272.gd")
const C497 := preload("res://scripts/level/cam497/cam497.gd")
const C92 := preload("res://scripts/level/cam92/cam92.gd")
const Z := preload("res://scripts/level/lens573/lens573.gd")
func _ready() -> void:
	for i in 480: await get_tree().process_frame
	var boxes := []; var c146: Node
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("cam146/cam146.gd"): c146 = n
	if c146 == null or not C497.ON: print("[lens573-test] ALL PASS: off here (phone, or no cam146 / cam497)"); get_tree().quit(0); return
	for rid in c146.blocks:
		var e: Dictionary = c146.blocks[rid]
		if not is_instance_valid(e.n) or e.ms.any(func(x): return not is_instance_valid(x)): continue
		var b: AABB = c146._box(e.ms, e.inst.filter(func(x): return is_instance_valid(x[0])))
		if b.end.y >= 0.6 and b.size.y >= 1.0: boxes.append([b, true])
	for e in C92._reg: boxes.append([e.box, false])
	var bad := 0; var pieces := 0; var worst := 0; var most := 0
	for q in boxes:
		var t := Time.get_ticks_usec()
		var gone: Array = C497.with(q[0], L272.pieces_for(q[0])) if q[1] else Z.whole(C497._on(q[0]), C497._idx, C497.CELL)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		most = maxi(most, gone.size())
		var ids := {}
		for it in gone: ids[Z.key(it)] = true
		var left := 0
		for cell in C497._idx.values():
			for it in cell:
				var b: AABB = it[3]
				if b.get_longest_axis_size() > 0.6 or not (q[0] as AABB).grow(4.0).intersects(b) or ids.has(Z.key(it)): continue
				var c := b.get_center()
				for g in gone:
					var a: AABB = g[3]
					if a.size.x < 0.1 or a.size.z < 0.1 or a.get_longest_axis_size() > 2.0: continue
					if c.x > a.position.x and c.x < a.end.x and c.z > a.position.z and c.z < a.end.z and b.position.y > a.position.y + 0.1 and b.position.y < a.end.y: left += 1; break
		pieces += left; bad += int(left > 0)
	var ok := boxes.size() > 300 and (bad == 0) == Z.ON
	print("[lens573-test] %s: %d props the camera can take away, %d leave loose pieces (%d); most pieces %d, slowest pick %d us (on=%s)" % ["ALL PASS" if ok else "FAILED", boxes.size(), bad, pieces, most, worst, Z.ON])
	get_tree().quit(0 if ok else 1)
