extends RefCounted
## env477 depot: Depot 7 and its bays. The hall and the container canyon in front of it (Pier D) are fight and traversal
## floors, and the facade was dressed by env396, so nothing goes on a floor or the facade:
##  - dust hanging in the light shafts under the hall's open roof (two slow mote volumes, warm, alpha only), and in the open
##    mouth of Bay 3 toward the Sky Berth;
##  - signs of the yard being worked: weathered tarps hung over the top edge of a few containers' free long sides, with
##    lashing straps at the ends. Only sides with 1.6 m of open air in front of them, nothing stacked on top, no sign within
##    5 m; a seeded pick. They ride look272's cam146 block hide (BLOCK_HIDE): when cam146 hides a container, its tarp and
##    straps go with it.
## `--no-env477-depot` = off.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K7 := preload("res://scripts/level/env477/env477_kit.gd")
const BLOCK_HIDE := true
const VIS := 90.0
const CANYON := Rect2(84.0, 8.0, 32.0, 44.0)          # Pier D in front of the facade (x 86..114, z 10..50), grown 2 m
const TARPS := [Color(0.28, 0.42, 0.6), Color(0.5, 0.52, 0.32), Color(0.78, 0.44, 0.2), Color(0.55, 0.56, 0.58), Color(0.3, 0.5, 0.46)]
const MAX_TARPS := 7
static var tarped: Array = []     # (dev, --env477-hide-test) the AABBs of the tarped containers

static func build(L, B, host: Node3D) -> void:
	var log_on := OS.get_cmdline_user_args().has("--env477-log")
	tarped.clear()
	# dust in the hall's light shafts, and in Bay 3's mouth
	if L.islands.has("depot"):
		var r: Rect2 = L.islands["depot"]
		var y0 := float(L.heights.get("depot", 0.0))
		var c := Vector3(r.get_center().x, y0 + 3.4, r.get_center().y)
		host.add_child(K7.motes("E477_near_motes_hall_a", c + Vector3(-4, 0, -6), Vector3(6, 2.2, 6), 0, 40))
		host.add_child(K7.motes("E477_near_motes_hall_b", c + Vector3(4, 0, 7), Vector3(6, 2.2, 6), 1, 40))
		host.add_child(K7.motes("E477_near_motes_bay3", Vector3(r.end.x - 2.0, y0 + 2.6, r.get_center().y - 4.0), Vector3(2.0, 1.8, 4.0), 2, 22))
		if log_on: print("[env477] depot motes at ", c.snapped(Vector3.ONE * 0.1))
	# tarps over free container sides in the canyon
	var cands: Array = []
	for e in K7.boxes_in(L, CANYON):
		var ab: AABB = e[1]
		var s := ab.size
		var lng := maxf(s.x, s.z); var shr := minf(s.x, s.z)
		if s.y < 2.2 or s.y > 3.2 or lng < 4.5 or lng > 13.0 or shr < 2.0 or shr > 3.0: continue
		if not K7.ray(L, ab.get_center() + Vector3(0, s.y * 0.5 + 0.05, 0), ab.get_center() + Vector3(0, s.y * 0.5 + 1.2, 0)).is_empty(): continue   # something on top
		var along_x := s.x > s.z
		for sgn in [-1.0, 1.0]:
			var n := Vector3(0, 0, sgn) if along_x else Vector3(sgn, 0, 0)
			var half := (shr * 0.5)
			var o := Vector3(ab.get_center().x, ab.position.y, ab.get_center().z) + n * half
			var free := true
			for hy in [s.y * 0.5, s.y - 0.3]:
				for da in [-lng * 0.3, 0.0, lng * 0.3]:
					var u := Vector3.UP.cross(n)
					var p0: Vector3 = o + u * float(da) + Vector3(0, float(hy), 0) + n * 0.05
					if not K7.ray(L, p0, p0 + n * 1.6).is_empty(): free = false
			if not free or K7.near_sign(L, o + Vector3(0, s.y, 0), 5.0): continue
			cands.append([o, n, lng, s.y, ab])
	cands.sort_custom(func(a, b): return (a[0] as Vector3).x * 1000.0 + (a[0] as Vector3).z < (b[0] as Vector3).x * 1000.0 + (b[0] as Vector3).z)
	var rng := RandomNumberGenerator.new(); rng.seed = 477001
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i); var t = cands[i]; cands[i] = cands[j]; cands[j] = t
	var strap := Kit.paint("strap477", Color(0.16, 0.16, 0.17), 0.8, 0.2)
	var n_t := 0
	for cd in cands:
		if n_t >= MAX_TARPS: break
		if tarped.has(cd[4]): continue          # one tarp a container
		var o: Vector3 = cd[0]; var n: Vector3 = cd[1]; var lng: float = cd[2]; var h: float = cd[3]
		var W = Kit.Wall.new(o, n, lng, h, 4770 + n_t)
		var ww := rng.randf_range(1.8, 2.6)
		var a := rng.randf_range(-(lng * 0.5 - ww * 0.5 - 0.8), lng * 0.5 - ww * 0.5 - 0.8)
		Kit.tarp(B, W, a, h - rng.randf_range(1.2, 1.7), h - 0.02, ww, TARPS[rng.randi() % TARPS.size()], 4770 + n_t)
		for e in [-1.0, 1.0]:
			Kit.slab(B, W, "strap477", strap, e * (lng * 0.5 - 0.55), h * 0.5, 0.07, h - 0.04, 0.018)
		if log_on: print("[env477] depot tarp at ", (o + Vector3(0, h, 0)).snapped(Vector3.ONE * 0.1), " n ", n)
		tarped.append(cd[4])
		n_t += 1
