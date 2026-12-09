extends RefCounted
## snd50: where Skyharbor's ambient emitters (systems/ambient_emitters.gd) go. Anchored to the islands by name (Game.level.islands
## and .heights, final coordinates), so it follows the Spread pass and any later layout change; islands that do not exist are skipped.
## Placed ~1 s after the level is built (the islands are final by then). Fixed spots only; the voice budget (a handful of beds
## playing at once, nearest first) is the emitter node's job. Other workers: call `AmbientEmitters.of(level).add_kind(...)` from
## your own area code (see ambient_emitters.gd KINDS), tag your emitters (opts.tag) if you want to switch them off later.
##   Plaza        crowd murmur pockets, pigeon flocks, gulls, wind on the viaduct cables
##   Junkyard     chain clanks, relay hum at the works, machine hum at the halt, gulls, cable wind over the viaduct and gantries
##   Terrace      market chatter pockets in the bazaar and tea terrace, chimes, birds, a drone hum at the wash nook
##   Gardens      birdsong, flocks, gusts, drone hum at the conservatory
##   Docks        water lapping at the pier edges that face open air, hull and mooring creaks, gulls, clanks at the depot
##   Mast         wind on the cableway cables and the pylon, gusts at the dish, relay hum
##   Crane Yard   foundry hum, chain clanks, wind on the approach cables
## Vending machines (react44) get a hum of their own.

const AE := preload("res://scripts/systems/ambient_emitters.gd")

static var _n := 0
static var E: Node
static var isl: Dictionary
static var hs: Dictionary

static func place(L: Node) -> void:
	if not "islands" in L: return
	E = AE.of(L)
	if E == null: return
	isl = L.islands
	hs = L.heights if "heights" in L else {}
	_n = 0
	# plaza
	_at("plaza", "murmur_plaza", Vector2(-0.6, -0.2), 1.4); _at("plaza", "murmur_plaza", Vector2(0.6, 0.15), 1.4)
	_at("plaza", "murmur_plaza", Vector2(0.0, 0.7), 1.4)
	_at("plaza", "gulls", Vector2.ZERO, 14.0); _at("plaza", "flock", Vector2.ZERO, 8.0)
	_at("plaza_park", "birds", Vector2.ZERO, 3.5, {"radius": 4.0, "height": 3.0})
	_at("plaza_viaduct", "cable_wind", Vector2.ZERO, 6.0); _at("plaza_bridge_west", "cable_wind", Vector2.ZERO, 6.0)
	_at("causeway", "gust", Vector2.ZERO, 3.0)
	# junkyard
	_at("junk_heap", "chain_clank", Vector2.ZERO, 3.0, {"radius": 6.0}); _at("junk_hull", "chain_clank", Vector2.ZERO, 3.0, {"radius": 6.0})
	_at("junk_works", "hum_relay", Vector2(0.2, 0.0), 2.0); _at("junk_halt", "hum_machine", Vector2(-0.3, 0.0), 2.0)
	_at("junkyard", "gulls", Vector2.ZERO, 16.0); _at("junk_lookout", "gust", Vector2.ZERO, 3.0)
	_at("junk_viaduct", "cable_wind", Vector2.ZERO, 6.0); _at("junk_halt_gantry", "cable_wind", Vector2.ZERO, 6.0); _at("junk_works_gantry", "cable_wind", Vector2.ZERO, 5.0)
	# market terrace and the bazaar
	_at("bazaar", "murmur_market", Vector2(-0.3, 0.0), 1.5); _at("bazaar", "murmur_market", Vector2(0.4, 0.1), 1.5)
	_at("tea_terrace", "murmur_market", Vector2.ZERO, 1.5, {"db": -17.0}); _at("terrace", "murmur_market", Vector2(0.1, 0.0), 1.5)
	_at("lantern_loft", "chimes", Vector2.ZERO, 3.0); _at("chime_perch", "chimes", Vector2.ZERO, 2.0)
	_at("tier2", "birds", Vector2.ZERO, 4.0, {"radius": 4.0, "height": 3.0}); _at("wash_nook", "hum_drone", Vector2.ZERO, 2.5)
	_at("bazaar", "flock", Vector2.ZERO, 9.0)
	# roof gardens
	for g in ["gardens", "conservatory", "hive_grove", "promenade", "tier4"]:
		_at(g, "birds", Vector2.ZERO, 4.5, {"radius": 7.0, "height": 3.0})
	_at("gardens", "flock", Vector2.ZERO, 8.0); _at("hive_grove", "gust", Vector2.ZERO, 3.0)
	_at("conservatory", "hum_drone", Vector2(0.2, 0.0), 2.5)
	# docks: lapping where the pier edge meets open air, creaks at the mooring edges
	for p in ["pier_a", "pier_b", "pier_c", "pier_d", "depot", "berth", "pier_barge"]:
		_edges(p, "water_lap", -0.3)
	for p in ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "pier_barge"]:
		_at(p, "hull_creak", Vector2.ZERO, 1.2, {"radius": 7.0})
	_at("depot", "gulls", Vector2.ZERO, 12.0); _at("depot", "chain_clank", Vector2.ZERO, 3.0, {"radius": 7.0}); _at("pier_gangway", "cable_wind", Vector2.ZERO, 5.0)
	# signal mast
	_at("mast_cable_station", "cable_wind", Vector2.ZERO, 7.0); _at("mast_terminal", "cable_wind", Vector2.ZERO, 7.0)
	_at("mast_pylon_top", "cable_wind", Vector2.ZERO, 4.0); _at("dish_deck", "gust", Vector2.ZERO, 3.0); _at("mast_pylon_top", "gust", Vector2.ZERO, 3.0)
	_at("mast_landing", "hum_relay", Vector2.ZERO, 2.0); _at("gallery", "gulls", Vector2.ZERO, 12.0)
	# crane yard
	_at("yard_foundry", "hum_machine", Vector2.ZERO, 2.5); _at("yard_pen", "chain_clank", Vector2.ZERO, 3.0, {"radius": 6.0})
	_at("yard_row", "chain_clank", Vector2.ZERO, 3.0, {"radius": 7.0}); _at("arena", "gust", Vector2.ZERO, 6.0)
	_at("yard_approach_span", "cable_wind", Vector2.ZERO, 6.0); _at("yard_liftbridge", "cable_wind", Vector2.ZERO, 6.0)
	_at("causeway_2", "gust", Vector2.ZERO, 3.0)
	# vending machines (react44 places them over the next few frames)
	if E.get_tree():
		var we: WeakRef = weakref(E); var wl: WeakRef = weakref(L)     # fix165: weak refs (a lambda capturing a freed node errors when called)
		E.get_tree().create_timer(4.0).timeout.connect(func():
			if we.get_ref() != null and wl.get_ref() != null: _vending(wl.get_ref()))     # story152: not for a scene Quit to Title already freed
	if OS.get_cmdline_user_args().has("--snd50-log"):
		print("[snd50] placed %d beds and %d bursts (%d skipped on this device)" % [E.beds.size(), E.bursts.size(), _n])

## an emitter on island `name`: `off` is a fraction of its half-size from the centre, `up` metres over its floor
static func _at(name: String, kind: String, off: Vector2, up: float, opts := {}) -> void:
	if not isl.has(name): return
	# a phone sounds out the extras: every third emitter is left out of the (already cut) set
	if preload("res://scripts/device.gd").phone():
		_n += 1
		if _n % 3 == 0: return
	var r: Rect2 = isl[name]
	var c := r.get_center() + Vector2(off.x * r.size.x * 0.5, off.y * r.size.y * 0.5)
	var o: Dictionary = opts.duplicate()
	if o.has("radius"): o["radius"] = minf(float(o.radius), minf(r.size.x, r.size.y) * 0.4)
	E.add_kind(kind, Vector3(c.x, float(hs.get(name, 0.0)) + up, c.y), o)

## an emitter on each side of island `name` that faces open air (no other island within 3 m outside that edge's middle)
static func _edges(name: String, kind: String, up: float) -> void:
	if not isl.has(name): return
	var r: Rect2 = isl[name]
	var y := float(hs.get(name, 0.0)) + up
	var c := r.get_center()
	for s in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var e: Vector2 = c + Vector2(s.x * r.size.x * 0.5, s.y * r.size.y * 0.5)
		var out: Vector2 = e + s * 3.0
		var blocked := false
		for o in isl:
			if o != name and (isl[o] as Rect2).has_point(out): blocked = true; break
		if blocked: continue
		if preload("res://scripts/device.gd").phone():
			_n += 1
			if _n % 2 == 0: continue
		E.add_kind(kind, Vector3(e.x, y, e.y))

static func _vending(L: Node) -> void:
	var R: Node = L.get_node_or_null("React44")
	if R == null or not "items" in R: return
	var k := 0
	for it in R.items:
		if it.get("fx", "") == "vend" and k < 6:
			E.add_kind("hum_vending", it.home + Vector3(0, 1.0, 0)); k += 1
	if OS.get_cmdline_user_args().has("--snd50-log"): print("[snd50] vending hums: ", k)
