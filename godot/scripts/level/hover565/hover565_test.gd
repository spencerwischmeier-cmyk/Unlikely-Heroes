extends Node
## `--hover565-test`: every planter plant's foot is in its soil and every shutter pair is closed (flag on, PC); the old gaps with it off.
const H := preload("res://scripts/level/hover565/hover565.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	for i in 240: await get_tree().process_frame
	var soils := []; var plants := []; var leaves := []
	for m in get_tree().root.find_children("L64_*", "MultiMeshInstance3D", true, false):
		for x: Transform3D in m.get_meta("xforms", []):
			var g: Transform3D = m.global_transform * x; var s := g.basis.get_scale()
			if (s - Vector3(1.6, 0.06, 0.6)).length() < 0.01: soils.append(g)
			elif absf(s.y / s.x - 0.9) < 0.001 and absf(s.z - s.x) < 0.001 and s.x > 0.27 and s.x < 0.51: plants.append(g)
			elif (s - Vector3(0.5, 1.3, 0.05)).length() < 0.01: leaves.append(g)
	var n := 0; var worst := -9.0; var least := 9.0
	for so: Transform3D in soils:
		for p: Transform3D in plants:
			var d := so.affine_inverse() * p.origin
			if absf(d.x) > 0.55 or absf(d.z) > 0.6 or p.origin.y < so.origin.y or p.origin.y > so.origin.y + 0.6: continue
			var gap := p.origin.y - p.basis.get_scale().y * 0.5 - (so.origin.y + 0.03)
			n += 1; worst = maxf(worst, gap); least = minf(least, gap)
	var pairs := 0; var open := 0
	for i in leaves.size():
		for j in range(i + 1, leaves.size()):
			var d: float = leaves[i].origin.distance_to(leaves[j].origin)
			if d < 1.3: pairs += 1; open += int(d > 0.55)
	var ok := n > 0 and pairs > 0 and (worst <= 0.0 and least > -0.1 and open == 0) if H.ON else (H.half() == 0.62 and H.drop(0.4) == 0.0 and open == pairs)
	print("[hover565-test] %s: %d plants in %d planters, gap to the soil %.3f to %.3f m; %d shutter pairs, %d open (on=%s)" % ["ALL PASS" if ok else "FAILED", n, soils.size(), least, worst, pairs, open, H.ON])
	get_tree().quit(0 if ok else 1)
