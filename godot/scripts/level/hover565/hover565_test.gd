extends Node
## `--hover565-test`: every planter plant's foot is in its soil and every shutter pair is closed (flag on, PC); the old gaps with it off.
const H := preload("res://scripts/level/hover565/hover565.gd")
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	for i in 240: await get_tree().process_frame
	var soils := []; var plants := []; var leaves := []
	for m in get_tree().root.find_children("L64_*", "MultiMeshInstance3D", true, false):
		var mb: Vector3 = m.multimesh.mesh.get_aabb().size
		for x: Transform3D in m.get_meta("xforms", []):
			var g: Transform3D = m.global_transform * x; var s := g.basis.get_scale(); var w := s * mb      # drawn size, look64's boxes and trim530's shapes
			if absf(w.x - 1.62) < 0.04 and w.y < 0.1 and absf(w.z - 0.62) < 0.04: soils.append(g)
			elif absf(s.y / s.x - 0.9) < 0.001 and absf(s.z - s.x) < 0.001 and s.x > 0.27 and s.x < 0.51: plants.append(g)
			elif absf(w.x - 0.51) < 0.03 and absf(w.y - 1.3) < 0.03 and w.z < 0.1: leaves.append(g)
	var n := 0; var worst := -9.0; var least := 9.0
	for so: Transform3D in soils:
		for p: Transform3D in plants:
			var d := so.orthonormalized().affine_inverse() * p.origin      # m
			if absf(d.x) > 0.88 or absf(d.z) > 0.36 or p.origin.y < so.origin.y or p.origin.y > so.origin.y + 0.6: continue
			var gap := p.origin.y - p.basis.get_scale().y * 0.5 - (roundf(so.origin.y - 0.6) + H.SOIL)
			n += 1; worst = maxf(worst, gap); least = minf(least, gap)
	var pairs := 0; var open := 0
	for i in leaves.size():
		for j in range(i + 1, leaves.size()):
			var d: float = leaves[i].origin.distance_to(leaves[j].origin)
			if d < 1.3: pairs += 1; open += int(d > 0.55)
	var ok := n > 0 and pairs > 0 and leaves.size() == pairs * 2 and (worst <= 0.0 and least > -0.1 and open == 0) if H.ON else (H.half() == 0.62 and H.drop(0.4) == 0.0 and open == pairs)
	print("[hover565-test] %s: %d plants in %d planters, gap to the soil %.3f to %.3f m; %d shutter pairs, %d open (on=%s)" % ["ALL PASS" if ok else "FAILED", n, soils.size(), least, worst, pairs, open, H.ON])
	get_tree().quit(0 if ok else 1)
