extends RefCounted
## Sky zones: the two "activate" story zones reworked so their guards fight Vesk where he can hit back
## (final world coordinates; the runtime, effects and the spin-up rules live in scripts/systems/sky_zones.gd).
##   turbines  WIND TURBINES: throwing a turbine's breaker starts a spin-up of a few seconds; a squad drops onto
##             that pier as it starts, and any bot standing on the breaker jams it. Three piers, three squads.
##             No guards wait on islands Vesk can't reach any more.
##   mast      SIGNAL MAST: two cranks on the dish deck and the fine-tune crank up on the spire lookout, so the
##             last step is the climb round the spiral catwalk. Each crank's broadcast draws a light squad in
##             to wherever Vesk is.
## `--no-skyzones` leaves both zones as they were.

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-skyzones")

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

static func build(L) -> void:
	if not on(): return
	var t := _zone(L, "turbines")
	if not t.is_empty() and t.get("switches", []).size() == 3:
		t.driver = "SkyZones"
		t.objective = "Bring the three dock wind turbines back online"
		t.progress_text = "Wind turbines online: %d of %d"
		t.guards = []
		# per breaker: spin-up seconds, the squad that drops onto its pier, where a player stands to hit it (tests)
		var sw: Array = t.switches
		var spec := [
			{ hold = 6.0, squad = { island = "pier_a", roller = 1, hornet = 2 } },
			{ hold = 7.0, squad = { island = "pier_b", roller = 1, plated = 1, hornet = 2 } },
			{ hold = 9.0, squad = { island = "pier_c", roller = 2, welder = 1, hornet = 2, patch = 1 } },
		]
		for i in 3:
			sw[i].hold = spec[i].hold; sw[i].squad = spec[i].squad
			var c: Vector2 = (L.islands[spec[i].squad.island] as Rect2).get_center()
			var to := (c - Vector2(sw[i].pos.x, sw[i].pos.z)).normalized()
			sw[i].stand = sw[i].pos + Vector3(to.x, 0, to.y) * 4.0 + Vector3(0, 0.3, 0)
	var m := _zone(L, "mast")
	if not m.is_empty() and m.get("switches", []).size() == 3 and L.islands.has("dish_deck"):
		var S := preload("res://scripts/level/layout/spread.gd")
		m.driver = "SkyZones"
		m.objective = "Turn the dish cranks, then climb the spire to the lookout's fine-tune crank"
		m.progress_text = "Relay dish aligned: %d of %d cranks"
		var deck: Rect2 = L.islands.dish_deck
		m.guards = [{ rect = deck, y = 20.0, hornet = 1 }]
		# the spire lookout (top of the spiral catwalk, see mast_build._helix), in final coordinates
		var lc: Vector3 = S.at(Vector3(20.6 + cos(deg_to_rad(675.0)) * 3.5, 28.4, -40.6 + sin(deg_to_rad(675.0)) * 3.5))
		var sw: Array = m.switches
		var into := Vector2(deck.get_center().x - lc.x, deck.get_center().y - lc.z).normalized()
		sw[2].pos = Vector3(lc.x - into.x * 0.55, lc.y, lc.z - into.y * 0.55)
		sw[2].yaw = atan2(into.x, into.y); sw[2].label = "FINE TUNE"
		sw[2].stand = Vector3(lc.x + into.x * 0.6, lc.y + 0.3, lc.z + into.y * 0.6)
		for i in 2: sw[i].stand = sw[i].pos.lerp(Vector3(deck.get_center().x, 20.0, deck.get_center().y), 0.6) + Vector3(0, 0.3, 0)
		# squads by cranks done: the first crank's broadcast brings two hornets up to the deck, the second sends
		# one after Vesk on the climb. Only fliers: a roller's shove on the small deck would be a cheap fall
		m.squads = [{ after = 1, island = "dish_deck", y = 20.0, hornet = 2 }, { after = 2, island = "dish_deck", y = 20.0, hornet = 1 }]
