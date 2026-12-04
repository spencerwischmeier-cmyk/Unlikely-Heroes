extends RefCounted
## Mid-game encounter mix (2026-12-04): the story fights between the Dock Plaza and the Signal Mast got the same
## few setups over and over (a roller swarm at the start of nearly every fight, the docks' last wave and the first
## turbine's squad both "a roller and two hornets" on the same pier, five kinds at once in the gardens' last wave).
## Final world coordinates; runs after the w_ files (fight polish, sky zones), whose cues and pacing it keeps.
##   docks     LANE RUSH  the first wave is three rollers (was four, right after the plaza's swarm and the gangway
##             skirmish's pair) that drop in at the far end of Pier A from Vesk and roll down the pier at him, past
##             a hanging cargo crate and the volt drums (story.gd `at` drop marks, `at_mirror`): a shot at the crate
##             as they pass flattens the lot. `--no-mix-docks`
##   turbines  JAMMERS  the first breaker's squad is a Plated Roller and a Scrap Roller (was a roller and two
##             hornets, the docks' last wave again): ground bots that roll in onto the breaker and jam it, so the
##             first turbine shows what "keep bots off the breaker" means before the hornet squads on the far
##             piers. `--no-mix-turbines`
##   terrace   WELD LINES  the opener is two rollers and a Spot Welder on the open market floor (was three rollers
##             and a hornet): the welder Vesk just met on Pier C, now in a simple pairing where hopping its bead
##             while rollers close in is the whole puzzle. `--no-mix-terrace`
##   gardens   TWO BEATS  the last wave (roller, Plated Roller, hornet, welder and Patch Drone at once) is split:
##             the Patch Drone taping a Plated Roller with one roller for company ("swat the medic first" with
##             nothing else in the way), a short breather (story.gd `breather_wave`), then the welder and a hornet
##             as the called final wave. Same bots, fewer at once on a deck with open drops. `--no-mix-gardens`
##   pier C    VOLT DRUMS  two pairs of volt drums on Pier C, where the turbines' biggest squad (two rollers, a
##             welder, two hornets, a patch drone) lands with nothing there to fight with; through
##             systems/hazards.gd (Game.level meta "hazard_extra"). `--no-mix-drums`
## `--no-encounter-mix` turns all of it off (the waves and squads are as before).

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if args().has("--no-encounter-mix"): return false
	return part == "" or not args().has("--no-mix-" + part)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

static func build(L) -> void:
	if not on(): return
	var d := _zone(L, "docks")
	# Pier A (x 58..80, z 16..44): the east end, beyond the crate on the jib at (+5, +3); mirrored, the west end by
	# the other crate (-6, 0) and the volt drums (-10, -3), for a Vesk who has already walked east
	if on("docks") and (d.get("waves", []) as Array).size() == 3:
		d.waves[0] = { roller = 3, at = [Vector2(8.5, 1.0), Vector2(8.5, 4.0), Vector2(7.5, -1.5)], at_mirror = true }
	var t := _zone(L, "turbines")
	if on("turbines") and t.get("driver", "") == "SkyZones" and (t.get("switches", []) as Array).size() == 3:
		var sq: Dictionary = t.switches[0].get("squad", {})
		if sq.get("island", "") == "pier_a":
			t.switches[0].squad = { island = "pier_a", plated = 1, roller = 1 }
	var tr := _zone(L, "terrace")
	if on("terrace") and (tr.get("waves", []) as Array).size() == 2:
		tr.waves[0] = { roller = 2, welder = 1 }
	var g := _zone(L, "gardens")
	if on("gardens") and (g.get("waves", []) as Array).size() == 2:
		g.waves = [g.waves[0], { plated = 1, patch = 1, roller = 1 }, { welder = 1, hornet = 1 }]
		g.breather_wave = 2; g.breather_delay = 3.5
	if on("drums") and L.islands.has("pier_c"):
		var extra: Dictionary = L.get_meta("hazard_extra", {})
		# Pier C (x 90..106, z -46..-30, top 6): the west half, by the rail landing, and the east side; both well
		# clear of the breaker (100.5, -43.5) and its jam ring
		extra["pier_c"] = { rect = L.islands.pier_c, y = float(L.heights.get("pier_c", 6.0)), theme = "docks",
			items = [["barrel", Vector2(-5.0, -2.5)], ["barrel", Vector2(-4.2, -1.7)],
				["barrel", Vector2(5.0, 2.5)], ["barrel", Vector2(5.8, 3.3)]] }
		L.set_meta("hazard_extra", extra)
