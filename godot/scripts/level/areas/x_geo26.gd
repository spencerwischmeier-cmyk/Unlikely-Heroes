extends RefCounted
## Collision and fall QA, second pass (geo26), final world coordinates. Measured with systems/zz_geo_probe.gd
## (now stepping physics at the game's real rate when sped up, and screening out runs that are plainly clear,
## so the islands-wide sweep finishes): see the notes on each part below.
##   Signal Mast fourth ledge: geo23's catch rails round the old fourth ledge have colliders 3 m tall (0.6 m
##   above the deck) so a walk off the deck can't land on a top bar and topple over; above the visible rail
##   that was an invisible wall. The rails now show it: their posts carry on up to a second top bar and glow
##   line at the collider's height, a catch fence you can see from the deck.
##   Relay Pylon (the Signal Mast's opening fight, 13 m up): the east railing's 4 m gap for the pylon lift was
##   a hole to the clouds whenever the lift was up at the pylon top (most of its 9 s cycle); 3 of 40 probe
##   runs off the pylon went down it. It gets a lift gate like the plaza's: down unless the lift is at the
##   pylon stop.
##   Plaza lift gate (level/rail_bar.gd): it read the cargo lift's node position, which (an AnimatableBody3D
##   synced to physics) trails the lift by a physics step, so it opened and shut a step late each way per lift
##   cycle (geo23's "8 frames" was the probe's 4x-long steps; 2 at the real rate). It now works the lift's
##   position out from the level's mover entry, stepping after the level (process_physics_priority).
##   Dock Plaza north edge: the fence's gap for the old causeway walkway is 10 m (x -11..-1) but the walkway is
##   6 m (x -9..-3) and has no rails, so 2 m slots either side of it dropped Vesk off the plaza mid-fight (the
##   plaza fight spans the whole deck). The slots are railed and the walkway's sides railed through to the
##   Freight Approach's railings (which start 1 m further out, at x -10 and -2).
##   Dock Plaza clock balcony plinths: the four 0.4 m stone plinths under the balcony posts were a lip Vesk
##   stopped dead on (too narrow for the step-up to find footing) under a post that had no collider at all.
##   Each plinth and post is now one round collider the height of the post, so he slides round it.
## Named x_ so it runs after x_geo23.gd (which it builds on) and before the y_ look passes.
## `--no-geo26` leaves all of it out.

const MastBuild := preload("res://scripts/level/mast/mast_build.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const Geo23 := preload("res://scripts/level/areas/x_geo23.gd")

static var _post: CylinderMesh

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-geo26")

static func build(L) -> void:
	if not on(): return
	_plaza(L)
	if Geo23.on():
		_mast(L)
		_pylon(L)
		_gates(L)

## the upper half of a catch fence from floor point a to b: posts from the rail's top bar (1 m) up to h, and a
## white top bar with a cyan glow line under it at h (same pieces as x_geo23.rail). Posts at the rail's own
## post spots (i = 0..n), skipping the ends that have none.
static func fence_top(L, root: Node3D, a: Vector3, b: Vector3, h: float, post_a: bool, post_b: bool) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.05: return
	var z := d / len
	var x := Vector3.UP.cross(z).normalized()
	var bs := Basis(x, z.cross(x), z)
	var mid := (a + b) * 0.5
	var ub: BoxMesh = MastBuild.unit_box()
	for e in [[h - 0.05, 0.1, L.mat_white], [h - 0.17, 0.04, L.glow_cyan]]:
		var mi := MeshInstance3D.new(); mi.mesh = ub; mi.material_override = e[2]
		root.add_child(mi); mi.transform = Transform3D(bs.scaled_local(Vector3(e[1], e[1], len)), mid + Vector3(0, e[0], 0))
	if _post == null:
		_post = CylinderMesh.new(); _post.top_radius = 0.05; _post.bottom_radius = 0.05; _post.height = 1.0
		_post.radial_segments = 8; _post.rings = 1
	var n := maxi(1, roundi(len / 2.4))
	var ph := h - 1.0
	for i in n + 1:
		if (i == 0 and not post_a) or (i == n and not post_b): continue
		var p := a.lerp(b, float(i) / n)
		var mi := MeshInstance3D.new(); mi.mesh = _post; mi.material_override = L.mat_white
		root.add_child(mi); mi.position = p + Vector3(0, 1.0 + ph * 0.5, 0); mi.scale = Vector3(1, ph, 1)

# ------------------------------------------------------------------ Signal Mast
static func _mast(L) -> void:
	if not L.islands.has("dish_deck"): return
	var r: Rect2 = L.islands.dish_deck
	var B := MastBuild
	var i := 0.12
	# the fourth ledge's rails, as x_geo23._mast builds them (collider 3.0 m over the 17.6 ledge)
	var lc: Vector3 = S.at(Vector3(B.C.x + 6.5 * cos(deg_to_rad(111.0)), 0, B.C.z + 6.5 * sin(deg_to_rad(111.0))))
	var lx0 := lc.x - 1.25 + i; var lx1 := lc.x + 1.25 - i
	var ly := 17.6; var lz1 := lc.z + 1.25 - i; var lzd := r.end.y + 0.05
	var root := Node3D.new(); root.name = "Geo26Mast"; L.add_child(root)
	var h := 2.95       # just under the 3.0 collider; 0.55 m over the deck beside the hop-up opening
	fence_top(L, root, Vector3(lx0, ly, lzd), Vector3(lx0, ly, lz1), h, false, true)
	fence_top(L, root, Vector3(lx0, ly, lz1), Vector3(lx1, ly, lz1), h, false, true)
	fence_top(L, root, Vector3(lx1, ly, lz1), Vector3(lx1, ly, lzd), h, false, false)

# ------------------------------------------------------------------ Dock Plaza
static func _plaza(L) -> void:
	if not L.islands.has("plaza"): return
	var Y := 0.0
	var i := 0.12
	# north: plaza edge z 14, walkway x -9..-3 from z 9 to 14, Freight Approach railings at x -10 / -2 from z 9
	var R := Geo23
	R.rail(L, Vector3(-11.0, Y, 14.0), Vector3(-9.0 + i, Y, 14.0), false, true)
	R.rail(L, Vector3(-9.0 + i, Y, 14.0), Vector3(-9.0 + i, Y, 9.0), false, false)
	R.rail(L, Vector3(-9.0 + i, Y, 9.0 - i), Vector3(-10.0, Y, 9.0 - i), true, false)
	R.rail(L, Vector3(-1.0, Y, 14.0), Vector3(-3.0 - i, Y, 14.0), false, true)
	R.rail(L, Vector3(-3.0 - i, Y, 14.0), Vector3(-3.0 - i, Y, 9.0), false, false)
	R.rail(L, Vector3(-3.0 - i, Y, 9.0 - i), Vector3(-2.0, Y, 9.0 - i), true, false)
	# the clock balcony's post plinths (areas/plaza.gd _clock_tower): one round collider each, post height
	var spots := [Vector2(13.3, 19.3), Vector2(21.7, 19.3), Vector2(13.3, 26.2), Vector2(21.7, 26.2)]
	var found := 0
	for c in L.get_children():
		if not (c is MeshInstance3D) or c.get_child_count() == 0: continue
		var cp: Vector3 = (c as Node3D).position
		if absf(cp.y - 0.2) > 0.01: continue
		for sp: Vector2 in spots:
			if Vector2(cp.x, cp.z).distance_to(sp) > 0.01: continue
			for b in c.get_children():
				if b is StaticBody3D:
					for cs in b.get_children(): if cs is CollisionShape3D: (cs as CollisionShape3D).disabled = true
					found += 1
	if found == 0: return          # the plaza dressing moved on: leave it be
	var sh := CylinderShape3D.new(); sh.radius = 0.4; sh.height = 4.5
	for sp: Vector2 in spots:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs)
		L.add_child(sb); sb.position = Vector3(sp.x, Y + 2.25, sp.y)

# ------------------------------------------------------------------ Relay Pylon lift gate
static func _pylon(L) -> void:
	if not L.islands.has("mast_pylon"): return
	var lift: Dictionary = {}
	for m in L.movers: if m.id == "mast_lift": lift = m
	if lift.is_empty(): return
	var B := MastBuild
	var pv: Vector3 = S.at(Vector3(B.P1.end.x, B.P1_Y, B.LIFT.z + 2.0))
	var bar: Node3D = Geo23.boom(L, pv, -PI / 2, 4.0, -1)
	bar.name = "PylonLiftGate"
	bar.mover = lift.body
	bar.dock = (lift.body.get_parent() as Node3D).to_global(lift.a)

# ------------------------------------------------------------------ boom bars / lift gate
static func _gates(L) -> void:
	for n in L.get_children():
		if not n.has_method("_player_in_line"): continue
		n.process_physics_priority = L.process_physics_priority + 1
		if n.mover:
			for m in L.movers: if m.body == n.mover: n.mv = m
