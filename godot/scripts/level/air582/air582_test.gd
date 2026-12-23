extends Node
## `--air582-test`: every rope hank look64 hung on a railing is on its bar, every hazard plate under the light strip; with the flag off they hang off it.
const A := preload("res://scripts/level/air582/air582.gd")
func _ready() -> void:
	for i in 300: await get_tree().process_frame
	var bodies := []
	for b in Game.level.find_children("*", "StaticBody3D", true, false):
		for c in b.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D and absf(minf(c.shape.size.x, c.shape.size.z) - 0.25) < 0.001 and absf(c.shape.size.y - 1.1) < 0.001: bodies.append(c)
	var n := {"hank": 0, "plate": 0}; var off := 0; var worst := 0.0
	for m in Game.level.find_children("L64_*", "MultiMeshInstance3D", true, false):
		var mb: Vector3 = m.multimesh.mesh.get_aabb().size
		for x: Transform3D in m.get_meta("xforms", []):
			var g: Transform3D = m.global_transform * x; var s := g.basis.get_scale(); var l := s * mb
			var kind := ""
			if maxf(l.x, maxf(l.y, l.z)) < 0.25 and minf(l.x, l.z) > 0.12 and absf(g.basis.y.normalized().y) < 0.01 and l.y < 0.12: kind = "hank"
			elif absf(l.x - 0.605) < 0.015 and absf(l.y - 0.182) < 0.015 and l.z < 0.05: kind = "plate"      # (wire606's has a rim and bolts)
			else: continue
			for c in bodies:
				var p: Vector3 = c.global_transform.affine_inverse() * g.origin; var h: Vector3 = c.shape.size * 0.5
				if absf(p.x) > h.x + 0.3 or absf(p.z) > h.z + 0.3 or absf(p.y) > 0.6: continue
				var side := absf(p.x) if h.x < h.z else absf(p.z)      # m from the bar's middle
				var y := p.y + 0.55; n[kind] += 1; worst = maxf(worst, side)
				off += int(side > 0.11 or y < 0.7)
				break
	var ok: bool = n.hank > 5 and n.plate > 5 and (off == 0 if A.ON else off > (n.hank + n.plate) * 0.9)
	if not A.ON and n.hank == 0: ok = true      # phones: none hung
	print("[air582-test] %s: %d hanks and %d plates on railings, %d off the bar, farthest %.3f m from its middle; %s (on=%s)" % ["ALL PASS" if ok else "FAILED", n.hank, n.plate, off, worst, A.stats, A.ON])
	get_tree().quit(0 if ok else 1)
