extends RefCounted
## Collision and fall QA fixes (geo23), final world coordinates. Found and measured with
## systems/zz_geo_probe.gd: `--geo-probe` (Vesk run in 8 directions from a grid over every fight floor) and
## `--geo-log` during the zone autoplayer (where he really left the floor before each fall).
##   Signal Mast dish deck (the zone autoplayer fell off it ~3.7 times a run):
##   - north-east corner: the railing gap for the spiral catwalk's bridge was ~2 m across a 1.1 m bridge, and
##     the bridge and the catwalk's bottom end had no rails at all, so backing away from a hornet dropped Vesk
##     off either side of the bridge or off the back of the first step. The deck rails now run to the bridge's
##     edges, the bridge has rails both sides, the near one turns along the first step to where the
##     catwalk's own outer rail starts, and the far one closes the back of the bottom step. The way onto the
##     catwalk (straight over the bridge, then left up the steps) is unchanged.
##   - north: a striped boom bar (level/rail_bar.gd) closes the dish rail's mouth while the rail is
##     locked (the fight) and swings up when it unlocks.
##   - south-west: the opening for the hop up from the old fourth ledge is cut to about the ledge's width, and the
##     fourth ledge gets rails on its three open sides, so a step back off the deck lands on the ledge and
##     stays there (one double jump back up) instead of going on down to the yard.
##   Roof Gardens: hedges along the fight floor's open edges and a boom bar over the locked Gardens Express
##   mouth (see _gardens below).
##   Pier A (the docks fight): the 8 m gap in the north railing for a 1 m rail is cut to 2.8 m with a boom bar
##   while the rail is locked, and a leftover 5 m gap in the west railing (it led nowhere since the areas
##   were spread apart) is railed.
##   Dock Plaza: the cargo lift's gap in the east railing gets a lift gate (down unless the lift is at the
##   plaza: before the turbines are powered the lift sits at Pier C and the gap was a hole in the plaza
##   fight) and the 1.5 m slot beside the lift's stop is railed; under the entrance arch the open edge either
##   side of the viaduct is railed, leaving the Twin Lines mouth.
## Named x_ so the gardens look pass (y_gardens_look.gd) leafs the new hedges like the old ones.
## `--no-geo23` leaves all of it out.

const G553 := preload("res://scripts/level/guard553/guard553.gd")
const MastBuild := preload("res://scripts/level/mast/mast_build.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const RailBar := preload("res://scripts/level/rail_bar.gd")
const P32 := preload("res://scripts/polish32.gd")
const T891 := preload("res://scripts/level/t891/t891.gd")      # the way on to the spiral catwalk

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-geo23")

static func build(L) -> void:
	if not on(): return
	_mast(L)
	_gardens(L)
	_docks(L)
	_plaza(L)

## a railing from floor point a to floor point b (any direction, may slope), drawn like L.railing (white top
## bar, cyan glow line, posts), with a solid collider. Posts at a and/or b on request (a railing that carries
## on from an existing one leaves its first post out). hc: collider height (taller where a fall from above
## could otherwise land on the top bar and topple off).
static func rail(L, a: Vector3, b: Vector3, post_a := true, post_b := true, root: Node3D = null, hc := 1.1, upright := false) -> void:
	var par: Node3D = root if root else L
	var d := b - a
	var len := d.length()
	if len < 0.05: return
	var z := d / len
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var bs := Basis(x, y, z)
	var mid := (a + b) * 0.5
	var ub: BoxMesh = MastBuild.unit_box()
	for e in [[1.0, 0.1, L.mat_white], [0.88, 0.04, L.glow_cyan]]:
		var mi := MeshInstance3D.new(); mi.mesh = ub; mi.material_override = e[2]
		par.add_child(mi); mi.transform = Transform3D(bs.scaled_local(Vector3(e[1], e[1], len)), mid + Vector3(0, e[0], 0)); G553.sloped(mi, e[0] < 0.9)
	var n := maxi(1, roundi(len / 2.4))
	for i in n + 1:
		if (i == 0 and not post_a) or (i == n and not post_b): continue
		var p := a.lerp(b, float(i) / n)
		var c: MeshInstance3D = L.cyl(p + Vector3(0, 0.5, 0), 0.05, 0.06, 1.0, L.mat_white, 8)
		G553.post(c)
		if root: c.reparent(root)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = Vector3(0.25, hc, len); cs.shape = sh; sb.add_child(cs); par.add_child(sb)
	sb.transform = Transform3D(bs, mid + Vector3(0, hc * 0.5, 0))
	if upright: cs.shape = T891.upright(a, b, 0.25, hc); sb.transform = Transform3D.IDENTITY

## a striped boom bar (level/rail_bar.gd) across a locked rail's mouth: pivot post at `pivot` (floor
## point), the arm reaching w metres along the node's -x (yaw turns it), solid while the rail is locked
static func boom(L, pivot: Vector3, yaw: float, w: float, rail_i: int) -> Node3D:
	var bar: Node3D = RailBar.new(); bar.name = "RailBar%d" % rail_i
	bar.level = L; bar.rail = rail_i; bar.w = w
	L.add_child(bar); bar.position = pivot; bar.rotation.y = yaw
	var post := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.09; cm.bottom_radius = 0.11; cm.height = 1.15; cm.radial_segments = 10; cm.rings = 1
	post.mesh = cm; post.material_override = L.mat_white; post.position = Vector3(0, 0.575, 0); bar.add_child(post)
	var arm := Node3D.new(); arm.position = Vector3(0, 0.95, 0); bar.add_child(arm); bar.arm = arm
	var bm := MeshInstance3D.new(); bm.mesh = MastBuild.unit_box(); bm.material_override = MastBuild.mats.get("hazard", L.mat_white)
	bm.position = Vector3(-w * 0.5, 0, 0); bm.scale = Vector3(w, 0.13, 0.13); arm.add_child(bm)
	var tip := MeshInstance3D.new(); tip.mesh = MastBuild.unit_box(); tip.material_override = L.glow_cyan
	tip.position = Vector3(-w + 0.06, 0, 0); tip.scale = Vector3(0.12, 0.16, 0.16); arm.add_child(tip)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = Vector3(w + 0.1, 1.1, 0.25); cs.shape = sh; cs.position = Vector3(-w * 0.5, 0.55, 0)
	sb.add_child(cs); bar.add_child(sb); bar.body = cs
	return bar

# ------------------------------------------------------------------ Signal Mast
static func _mast(L) -> void:
	if not L.islands.has("dish_deck"): return
	var r: Rect2 = L.islands.dish_deck               # x 16..24, z -52..-44
	var Y := 20.0
	var i := 0.12                                    # rails sit just inside the lip (as w_skyzones_polish)
	var zn := r.position.y + i; var xe := r.end.x - i; var zs := r.end.y - i
	var root := Node3D.new(); root.name = "Geo23Mast"; L.add_child(root)
	# --- north-east corner: the spiral catwalk's bridge (mast_build._helix, same numbers) ---
	var B := MastBuild
	var hr := 1.95; var a0 := deg_to_rad(135.0); var step := deg_to_rad(540.0) / 18.0
	var spire: Vector3 = S.at(B.SPIRE)
	var d0: Vector3 = S.at(Vector3(B.C.x + 3.6, Y, B.C.z - 3.6))
	var h0 := Vector3(spire.x + cos(a0) * hr, B.HELIX_Y0, spire.z + sin(a0) * hr)
	var u := Vector3(h0.x - d0.x, 0, h0.z - d0.z); var blen := u.length(); u /= blen
	var left := Vector3(u.z, 0, -u.x)                 # the side the catwalk climbs away to
	var off := 0.6                                    # rail line just outside the 1.1 m grate
	var yb := func(t: float) -> float: return Y + (B.HELIX_Y0 - Y) * clampf(t / blen, 0.0, 1.0)
	# where each bridge rail meets the deck's rail lines
	var tl := (zn - d0.z - left.z * off) / u.z
	var tr := (xe - d0.x + left.x * off) / u.x
	var pl := d0 + u * tl + left * off; pl.y = Y
	var pr := d0 + u * tr - left * off; pr.y = Y
	# the deck rails carry on to the bridge (north from x 22.4, east from z -50.6: w_skyzones_polish's gap)
	rail(L, Vector3(r.position.x + 6.4, Y, zn), pl, false, true, root)
	rail(L, Vector3(xe, Y, r.position.y + 1.4), pr, false, true, root)
	# near side: along the bridge to the catwalk's outer edge, then along the bottom step's outer edge to where
	# the catwalk's own outer rail starts (step 1)
	var ro := hr + 0.62
	var rel := d0 - spire; rel.y = 0.0               # = -u * |rel|
	var t_out := rel.length() - sqrt(ro * ro - off * off)
	var p1 := d0 + u * t_out + left * off; p1.y = yb.call(t_out)
	rail(L, pl, p1, false, true, root)
	var a1 := a0 + step
	var p2 := Vector3(spire.x + cos(a1) * ro, B.HELIX_Y0 + (B.HELIX_Y1 - B.HELIX_Y0) / 18.0, spire.z + sin(a1) * ro)
	rail(L, p1, p2, false, false, root, 1.1, T891.ON)      # t891: its tilted collider shut the way on to the catwalk
	# far side: along the bridge to its end, then in to the bottom step's inner corner (closes the back of it)
	var t_end := blen + 0.15
	var p3 := d0 + u * t_end - left * off; p3.y = B.HELIX_Y0
	rail(L, pr, p3, false, true, root)
	var p4 := Vector3(spire.x + cos(a0) * (hr - 0.62), B.HELIX_Y0, spire.z + sin(a0) * (hr - 0.62))
	rail(L, p3, p4, false, false, root)
	# --- north: boom bar over the dish rail's mouth while the rail is locked ---
	if L.R_YARD >= 0: boom(L, Vector3(r.position.x + 4.8, Y, zn), 0.0, 2.15, L.R_YARD)
	# --- south-west: the hop-up opening cut to the fourth ledge's width, rails round the ledge ---
	var lc: Vector3 = S.at(Vector3(B.C.x + 6.5 * cos(deg_to_rad(111.0)), 0, B.C.z + 6.5 * sin(deg_to_rad(111.0))))
	var lx0 := lc.x - 1.25 + i; var lx1 := lc.x + 1.25 - i
	if OS.get_cmdline_user_args().has("--geo-log") or OS.get_cmdline_user_args().has("--geo-probe"): print("[geo23] ledge4 centre ", lc, " deck ", r, " bridge ", d0, " -> ", h0)
	rail(L, Vector3(r.position.x + 3.6, Y, zs), Vector3(lx1 - 0.3, Y, zs), false, true, root)
	rail(L, Vector3(r.position.x + i, Y, zs), Vector3(lx0 + 0.35, Y, zs), false, true, root)
	# the ledge's rails' colliders reach 0.6 m above deck level (over the open drop only): with ordinary 1.1 m
	# ones a step off the deck landed on a top bar and toppled over it, and with ones near deck height the
	# step-up (player.gd, 0.42 m) carried him from the deck's edge onto one
	var ly := 17.6
	var lz1 := lc.z + 1.25 - i
	# a thin grate fills most of the 0.8 m slot between the ledge's north edge and the deck's side (a step back
	# off the ledge toward the deck dropped through it); the 0.4 m left by the deck is too narrow to fall through
	# and keeps the hop up from the maintenance ring landing where it did
	var fz0 := r.end.y + 0.42; var fz1 := lc.z - 1.25
	var fill: MeshInstance3D = MastBuild.boxm(root, Vector3(lc.x, ly - 0.06, (fz0 + fz1) * 0.5), Vector3(2.5, 0.12, fz1 - fz0 + 0.02), MastBuild.mats.get("grate", L.mat_white), true)
	fill.name = "Ledge4Fill"
	# the side rails run back to the deck's side (over the 0.8 m slot between the ledge and the deck, where a
	# diagonal step off the deck went through), no post on the open end
	var lzd := r.end.y + 0.05
	rail(L, Vector3(lx0, ly, lzd), Vector3(lx0, ly, lz1), false, true, root, 3.0)
	rail(L, Vector3(lx0, ly, lz1), Vector3(lx1, ly, lz1), false, true, root, 3.0)
	rail(L, Vector3(lx1, ly, lz1), Vector3(lx1, ly, lzd), false, false, root, 3.0)

# ------------------------------------------------------------------ Roof Gardens
## The Roof Gardens fight floor (8.8 m up) had hedges on only a few short stretches of its edge: with the
## zone autoplayer's edge rule off (walking at its target like a player who isn't watching his feet) it fell
## off about six times a fight, off every side. Hedges (the kit's own, so the look pass leafs them like the
## rest) now run along the open edges, leaving the ways on and off: the west two thirds of the entrance arch
## over the pillar landing (north-west, also the jump to the gull-nest ledge), the promenade (north), the
## Gardens Express rail mouth
## (east: a boom bar closes it while the rail is locked during the fight) and the waterfall corner where the
## secret ledge drop is (west, south of the channel's outflow). Original (pre-spread) coordinates: the kit's
## root is moved with the area.
static func _gardens(L) -> void:
	if not L.has_meta("garden_kit") or not L.islands.has("gardens"): return
	var K = L.get_meta("garden_kit")
	var Y := 8.8
	for h in [
			[Vector2(-33.5, -13.55), Vector2(-31.0, -13.55), 0.8],     # north: the arch's east third (the pillar hop lands at x -37)
			[Vector2(-27.0, -13.55), Vector2(-25.6, -13.55), 0.8],     # north: between the hedge and the promenade's bed
			[Vector2(-20.45, -14.3), Vector2(-20.45, -12.6), 0.8],     # north-east corner, on to the promenade's bed
			[Vector2(-20.45, -7.6), Vector2(-20.45, -0.9), 0.8],       # east, up to the Express mouth
			[Vector2(-20.45, 2.0), Vector2(-20.45, 3.55), 0.8],        # east, south of the mouth
			[Vector2(-28.3, 3.55), Vector2(-20.45, 3.55), 0.8],        # south, from the greenhouse to the corner
			[Vector2(-39.8, -11.5), Vector2(-39.8, 0.2), 0.4]]:        # west, outside the water channel
		K.hedge(h[0], h[1], Y, 1.0, h[2])
	# polish32 (`--no-polish32-hedges`): the south edge either side of the greenhouse was still open (beta pass 2:
	# 27 falls in 5 minutes, most walking through it): a hedge runs on behind the greenhouse between the two
	# south hedges. The waterfall corner (west, south of the channel) stays open for the secret ledge.
	if P32.on("hedges"): K.hedge(Vector2(-33.25, 3.55), Vector2(-28.25, 3.55), Y, 1.0, 0.8)
	K.flush()
	if L.R_CHUTE >= 0:
		var o: Vector3 = (K.root as Node3D).global_position     # the area's spread offset
		boom(L, Vector3(-20.3, Y, 1.9) + o, -PI / 2, 2.7, L.R_CHUTE)

# ------------------------------------------------------------------ Pier A
static func _docks(L) -> void:
	if not L.islands.has("pier_a"): return
	var at := func(x: float, z: float) -> Vector3: return S.at(Vector3(x, 0.0, z))
	# (original coordinates: pier A is x 28..50, z 16..44; level_skyharbor.gd's fence gaps)
	rail(L, at.call(28.0, 16.0), at.call(28.0, 21.0), false, false)            # west: the old gap to nowhere
	rail(L, at.call(40.0, 16.0), at.call(42.9, 16.0), false, true)             # north: either side of rail 1
	rail(L, at.call(45.7, 16.0), at.call(48.0, 16.0), false, false)
	if L.R_DOCKS_1 >= 0: boom(L, at.call(45.7, 16.0), 0.0, 2.8, L.R_DOCKS_1)

# ------------------------------------------------------------------ Dock Plaza
static func _plaza(L) -> void:
	if not L.islands.has("plaza"): return
	var Y := 0.0
	# under the entrance arch (pillars at x +-9.25): the viaduct is 8 m wide, the gap in the fence 16 m
	rail(L, Vector3(-8.35, Y, 46.0), Vector3(-4.0, Y, 46.0), true, true)
	rail(L, Vector3(-4.0, Y, 46.0), Vector3(-4.0, Y, 47.0), false, false)
	rail(L, Vector3(6.3, Y, 46.0), Vector3(4.0, Y, 46.0), true, true)          # the Twin Lines leave at x 7:
	rail(L, Vector3(7.8, Y, 46.0), Vector3(8.35, Y, 46.0), true, false)        # 1.5 m mouth (the line catches 1 m out)
	rail(L, Vector3(4.0, Y, 46.0), Vector3(4.0, Y, 47.0), false, false)
	# the cargo lift's stop on the east edge (lift pad z 13.5..18.5, fence gap z 14..20)
	var lift: Dictionary = {}
	for m in L.movers: if m.id == "cargo_lift": lift = m
	if lift.is_empty(): return
	rail(L, Vector3(22.0, Y, 18.6), Vector3(22.0, Y, 20.0), true, false)
	var bar: Node3D = boom(L, Vector3(22.0, Y, 18.6), -PI / 2, 4.6, -1)
	bar.mover = lift.body; bar.dock = lift.b
	bar.name = "LiftGate"
