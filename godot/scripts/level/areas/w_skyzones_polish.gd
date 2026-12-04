extends RefCounted
## Late-zone polish for the two sky zones (WIND TURBINES, SIGNAL MAST); runs after w_skyzones.gd, final coordinates.
##   - Dish deck railings: the 8 x 8 m deck had no rails, so a strafe or a dash while dodging hornets went
##     over the side (about half the damage a player took on the mast was the fall pip). Railings now run
##     round it, with gaps where you arrive or leave: the hook chain (east), the dish rail (north), the spiral
##     catwalk's bridge (north-east corner) and the hop up from the old fourth ledge (south-west).
##   - Mast squads: with the rails up, a roller's shove is no longer a cheap fall, so the dish fight gets a
##     ground bot besides the hornets: guard hornet + roller, first crank 2 hornets + roller, second crank a
##     hornet (it was four hornets in all: thin, and over in half a minute once the falls stopped). Measured
##     (weak autoplayer, Normal) at about 1.1 hull, a step above the Roof Gardens and the Relay Pylon.
##   - Turbines (runtime, systems/sky_zones.gd): keep-clear rings round the breakers and Dodger lines.
## `--no-late-polish` leaves all of it out (runtime parts: systems/sky_zones.gd checks the same flag).

const DECK_Y := 20.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-late-polish")

static func build(L) -> void:
	if not on(): return
	_deck_rails(L)
	_mast_squads(L)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

static func _mast_squads(L) -> void:
	var m := _zone(L, "mast")
	if m.get("driver", "") != "SkyZones" or not L.islands.has("dish_deck"): return
	var deck: Rect2 = L.islands.dish_deck
	m.guards = [{ rect = deck, y = DECK_Y, hornet = 1, roller = 1 }]
	m.squads = [{ after = 1, island = "dish_deck", y = DECK_Y, hornet = 2, roller = 1 },
		{ after = 2, island = "dish_deck", y = DECK_Y, hornet = 1 }]

static func _deck_rails(L) -> void:
	if not L.islands.has("dish_deck"): return
	var r: Rect2 = L.islands.dish_deck            # final: x 16..24, z -52..-44
	var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y
	var i := 0.12                                  # just inside the hazard-striped lip
	# north: gap for the dish rail (leaves the deck at x ~19.7) and the catwalk bridge (north-east corner)
	L.railing(x0 + i, z0 + i, x0 + 2.6, z0 + i, DECK_Y)
	L.railing(x0 + 4.8, z0 + i, x0 + 6.4, z0 + i, DECK_Y)
	# east: the hook chain swings in high over this side; keep the corner open for the bridge
	L.railing(x1 - i, z0 + 1.4, x1 - i, z1 - i, DECK_Y)
	# south: open at the west end, where the old fourth ledge hops up
	L.railing(x0 + 3.6, z1 - i, x1 - i, z1 - i, DECK_Y)
	# west: nothing comes in this way
	L.railing(x0 + i, z0 + i, x0 + i, z1 - i, DECK_Y)

## dish deck -> the spiral catwalk's bridge through the corner gap left in the railings (final coordinates)
static func traversal_cases(moves: Dictionary) -> Dictionary:
	if not on(): return {}
	return {
		deck_helix = [Vector3(22.6, 20.1, -50.6), atan2(2.6, -2.6), moves.run, 20.3, Rect2(23.4, -56.6, 5.4, 5.4), true, 2.5],
	}
