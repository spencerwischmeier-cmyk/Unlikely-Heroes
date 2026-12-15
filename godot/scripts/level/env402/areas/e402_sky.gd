extends RefCounted
## env402 sky: low rooftops on the floating districts (docks/sky.gd _districts: rocky disks, deck top at the centre's y,
## radius 20..30 m, 4..6 tall Meshy towers each) that the mast climb, the dish deck and the Relay Pylon look out over.
## Houses with pitched or flat roofs, chimneys, water tanks, aerials and a few round trees fill the deck between the
## towers (a fringe round the rim, 3 m in, clear of every tower: the side the islands see), all in the shared colour
## batches: a handful of draws for the whole sky. Built under SkyWorld so it moves with it; no visibility cut (they live 120-300 m out, in the fog).
## `--no-env402-sky` = off.
const K2 := preload("res://scripts/level/env402/env402_kit.gd")
const VIS := 0.0

static func build(L, B, host: Node3D) -> void:
	var sw := (L as Node).find_child("SkyWorld", false, false) as Node3D
	if sw == null: return
	host.get_parent().remove_child(host); sw.add_child(host)
	var decks: Array = []
	var towers: Array = []
	for c in sw.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var cm := (c as MeshInstance3D).mesh as CylinderMesh
			if is_equal_approx(cm.height, 3.0) and cm.radial_segments == 20: decks.append([(c as Node3D).position + Vector3.UP * 1.5, cm.top_radius])
		elif c is Node3D and not (c is GeometryInstance3D):   # the Meshy towers' holders (D_sky_tower, renamed when repeated)
			towers.append((c as Node3D).position)
	var rng := RandomNumberGenerator.new(); rng.seed = 402
	var n := 0
	for d in decks:
		var ctr: Vector3 = d[0]; var r: float = d[1]
		var placed: Array = []
		var want := int(r * 1.3)
		var tries := 0
		while placed.size() < want and tries < want * 12:
			tries += 1
			var a := rng.randf() * TAU
			var rr := rng.randf_range(r * 0.7, r - 3.0)        # a fringe round the rim: what the islands see of a district
			var p := ctr + Vector3(cos(a) * rr, 0, sin(a) * rr)
			var w := rng.randf_range(5.0, 8.5); var dd := rng.randf_range(4.5, 7.0)
			var rad := maxf(w, dd) * 0.6
			var ok := true
			for t in towers:
				if Vector2(t.x - p.x, t.z - p.z).length() < 6.0 + rad and absf(t.y - ctr.y) < 4.0: ok = false; break
			if ok:
				for q in placed:
					if Vector2(q[0].x - p.x, q[0].z - p.z).length() < q[1] + rad + 1.2: ok = false; break
			if not ok: continue
			placed.append([p, rad])
			if rng.randf() < 0.16:
				K2.tree(B, rng, p)
			else:
				K2.house(B, rng, p, a + PI * 0.5 + rng.randf_range(-0.2, 0.2), w, dd, rng.randf_range(4.5, 9.0))
			n += 1
	if OS.get_cmdline_user_args().has("--env402-log"): print("[env402] sky: ", decks.size(), " districts, ", towers.size(), " towers, ", n, " roofs/trees")
