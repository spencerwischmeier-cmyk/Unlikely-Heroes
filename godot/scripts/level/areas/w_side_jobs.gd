extends RefCounted
## Side jobs: optional challenges (four in level 1, five in the catalogue) spread over Skyharbor and the routes between its areas (final world
## coordinates, built after the routes). This file only lays out where each one lives and builds its still
## dressing (a hint sign, the pad's base, the NPC's crate stall); everything that moves, counts or rewards is
## in scripts/systems/side_jobs.gd, which reads the layout from the level's "side_jobs" meta.
##   Scrapline Sprint  (Scrapline Halt -> Plaza)   ramp, overhead cable, through six ring gates against the clock
##   Snoop Cams        (Dock Plaza and its routes) a stallkeeper asks Vesk to smash six Grudd spy cameras
##   Beat the Courier  (Roof Gardens -> Mast)      race a Grudd parcel drone over the hooks and down the cableway
##   Pop-Up Gallery    (the Berth, east docks)     OFF in level 1 (gal191, rosters/skyharbor.gd SIDE_JOBS); cardboard Grudd foremen pop up: whack or shoot them in time
##   Stamp Slam        (Sorting Works, junkyard)   air-slam five press stamps before the shift horn
## Nothing here has collision on the world layer, so no route can be blocked. `--no-challenges` leaves it all out.

const M := preload("res://scripts/mats.gd")
const S := preload("res://scripts/level/layout/spread.gd")

## gal191: a job the level leaves out (rosters/<level>.gd SIDE_JOBS) gets no pad base, sign or washer spot
static func has(id: String) -> bool:
	return preload("res://scripts/systems/side_jobs.gd").enabled(id)

static func on() -> bool:
	return S.on() and not OS.get_cmdline_user_args().has("--no-challenges")

## The layout (read by systems/side_jobs.gd). Positions are final world coordinates.
static func layout(L) -> Dictionary:
	var cable: Array = []
	if L.has_meta("rail_scrapline"):
		var c: Curve3D = L.rails[int(L.get_meta("rail_scrapline"))].curve
		for z in [88.0, 78.0, 67.0, 57.5]:
			var p := c.get_closest_point(Vector3(0, 4, z))
			cable.append(p + Vector3(0, 1.0, 0))
	else:
		cable = [Vector3(0, 7.2, 88), Vector3(0, 6.4, 78), Vector3(0, 5.3, 67), Vector3(0, 3.9, 57.5)]
	return {
		sprint = {
			pad = Vector3(-5.1, 0.0, 111.6), yaw = PI,
			# the ramp top, the cable (on the line itself) and the plaza end
			rings = [{ pos = Vector3(-5.1, 6.9, 98.6), r = 2.2 }] + cable.map(func(p): return { pos = p, r = 2.1 }) + [{ pos = Vector3(0, 1.5, 44.5), r = 3.2 }],
			sign = [Vector3(-8.6, 0, 112.2), PI],
		},
		cams = {
			npc = Vector3(-7.0, 0.0, 43.4), npc_yaw = PI * 0.85,
			# drop = true: sits on whatever is below (roofs, arches); otherwise on its own pole at that height
			cams = [
				{ pos = Vector3(-19.0, 0.0, 33.0), drop = true },       # west roof of the plaza
				{ pos = Vector3(15.5, 0.0, 41.5), drop = true },        # east roof
				{ pos = Vector3(-31.0, 0.0, 29.3), drop = true },       # on a Lantern Bridge gate post
				{ pos = Vector3(40.0, 3.85, 26.25), drop = false, h = 0.0 },  # on the Freight Gangway's truss
				{ pos = Vector3(-3.2, 0.0, 57.5), drop = false, h = 1.9 },    # a pole on the plaza viaduct
				{ pos = Vector3(-9.2, 0.0, 1.5), drop = false, h = 2.9 },     # a pole at the start of the Freight Approach
			],
		},
		courier = {
			pad = Vector3(-51.6, 8.8, -39.0), yaw = PI / 2,
			finish = { pos = Vector3(3.0, 7.6, -53.5), r = 2.8 },
			# the drone's line: over both hooks, the station, the cable, the terminal
			path = [Vector3(-51.6, 11.0, -39.0), Vector3(-44, 17.0, -40.3), Vector3(-34, 17.0, -39.7), Vector3(-27, 9.4, -40),
				Vector3(-23.4, 8.9, -40.5), Vector3(-15, 7.9, -43.0), Vector3(-6, 7.4, -47.0), Vector3(1.0, 7.9, -50.5), Vector3(3.0, 8.4, -53.5)],
			sign = [Vector3(-53.8, 8.8, -37.0), 0.0],
		},
		gallery = {
			pad = Vector3(155.0, 0.0, 22.5), yaw = 0.0,
			# pop-up slots on an arc in front of the pad (floor height found at run time)
			# plaza178: more candidates on three rings (the cradle arms, hull and crates hide some; systems/side_jobs.gd keeps the ones
			# on the pad's level that Vesk can see and shoot, up to nine)
			slots = _arc(Vector3(155.0, 0.0, 22.5), 0.0, 9.0, 9) if OS.get_cmdline_user_args().has("--no-plaza178") \
				else _arc(Vector3(155.0, 0.0, 22.5), 0.0, 5.5, 8) + _arc(Vector3(155.0, 0.0, 22.5), 0.0, 7.5, 10) + _arc(Vector3(155.0, 0.0, 22.5), 0.0, 9.5, 12),
			sign = [Vector3(150.6, 0, 23.0), PI / 2],
		},
		stamps = {
			plates = [Vector3(-36, 0, 99), Vector3(-30, 0, 101.5), Vector3(-26, 0, 95), Vector3(-40, 0, 107), Vector3(-22.5, 0, 104.5)],
			sign = [Vector3(-21.5, 0, 107.2), -PI / 2],
		},
	}

static func _arc(c: Vector3, yaw: float, r: float, n: int) -> Array:
	var out := []
	for i in n:
		var a := yaw + lerpf(-1.05, 1.05, float(i) / float(n - 1))
		out.append(c + Vector3(sin(a), 0, cos(a)) * (r + (1.6 if i % 2 == 1 else 0.0)))
	return out

static func build(L) -> void:
	if not on(): return
	var d := layout(L)
	L.set_meta("side_jobs", d)
	var dark: Material = L.mat_dark
	var paint := M.paint(Color(0.93, 0.7, 0.18))
	# start pads' bases (the glowing face and the spinning token are the system's)
	for k in ["sprint", "courier", "gallery"]:
		if not has(k): continue
		var p: Vector3 = d[k].pad
		L.cyl(p + Vector3(0, 0.05, 0), 1.35, 1.45, 0.1, dark, 24)
	L.hint_sign("SIDE JOB: SCRAPLINE SPRINT - stand on the pad, then race the cable through every gate to the plaza", d.sprint.sign[0], d.sprint.sign[1])
	L.hint_sign("SIDE JOB: BEAT THE COURIER - stand on the pad and race Grudd's parcel drone to the Mast terminal", d.courier.sign[0], d.courier.sign[1])
	if has("gallery"): L.hint_sign("SIDE JOB: POP-UP GALLERY - stand on the pad, then whack or shoot the cardboard foremen", d.gallery.sign[0], d.gallery.sign[1])
	L.hint_sign("SIDE JOB: STAMP SLAM - air-slam all five press stamps before the shift horn. The clock starts on the first one", d.stamps.sign[0], d.stamps.sign[1])
	# the stallkeeper's pitch: a crate counter and an awning (no collision: the plaza crowd walks round it)
	var n: Vector3 = d.cams.npc
	var f := Vector3(sin(d.cams.npc_yaw), 0, cos(d.cams.npc_yaw))
	var side := Vector3(f.z, 0, -f.x)
	var counter: MeshInstance3D = L.box(n - f * 0.9 + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.8), M.wood(Color(0.55, 0.38, 0.24)), false)
	counter.rotation.y = d.cams.npc_yaw
	for s in [-1.0, 1.0]:
		L.cyl(n - f * 1.3 + side * s * 1.2 + Vector3(0, 1.2, 0), 0.05, 0.05, 2.4, dark, 6)
	var awn: MeshInstance3D = L.box(n - f * 0.9 + Vector3(0, 2.45, 0), Vector3(2.8, 0.08, 1.6), paint, false)
	awn.rotation = Vector3(0.18, d.cams.npc_yaw, 0)
	# washers for each job's gold run: counted in the totals, handed out by the system (never placed in the world)
	for k in ["sprint", "cams", "courier", "gallery", "stamps"]:
		if not has(k): continue
		L.pickup_spots.append({ kind = "washer", id = "job_" + k, pos = Vector3.ZERO, reward = true })
