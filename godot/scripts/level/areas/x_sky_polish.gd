extends RefCounted
## Dodger's launch, the Wind Turbines and the Signal Mast, polished for a first-time player (final world coordinates;
## runs after the w_ files, so after w_skyzones.gd / w_skyzones_polish.gd / w_yard_polish.gd, whose fight balance it
## keeps). Changes the three story zones and hands the live parts to scripts/level/sky/sky_polish.gd:
##   Pacing (`--no-sky-fight-polish`)
##     Turbines  the WIND TURBINES banner waits for the docks' AREA CLEAR banner (it replaced it the same frame);
##               Dodger's "rail to the far piers is live" is no longer said as the docks clear (it sent players to
##               the rail before the first breaker, which is right there on Pier A; his "next breaker's out on the
##               far pier, ride the rail" says it after the first turbine); the objective follows the job ("ride the
##               rail out to the next breaker", "one turbine left"); a breaker's squad waits for a story line to finish
##               (not the crowd's chatter) and the spin-up idles at a third until it lands (systems/sky_zones.gd), so throwing the
##               first breaker during the arrival lines no longer drops a fight on them.
##     Mast      the dish deck's guards (hornet + roller) drop in as Dodger finishes "Turn the cranks and line it
##               up!" (story.gd guards_wait_cue; they dropped in on arrival, under his line); the objective names
##               each step: the two deck cranks and the spire's; "climb the spire catwalk to the lookout's fine-tune
##               crank" when that is the one left (it read "2 of 3 cranks").
##   Routes (with the pacing): a far breaker's beacon stands first where the rail out to its pier starts, and the
##   fine-tune crank's on the catwalk bridge off the deck (systems/wayfinding.gd, a switch's `via`).
##   Discoveries (`--no-sky-discoveries`), each remembered in the save; payouts and lines wait for quiet:
##     Junkyard  the crash board by Dodger's launch crank: "days since Dodger crashed" in chalk tally marks; once he
##               is flying, a wrench wipes it to a big zero
##     Turbines  the turbine crew's card game on Pier B, abandoned mid-hand (walk up to it: the pot)
##     Mast      the request-line radio on the dish deck: every whack changes the station; the first, Dodger rates it
##   Life: a gull dozes by each turbine breaker and flaps off when Vesk comes close or the breaker is thrown.
## `--no-sky-polish` turns all of it off (systems/sky_zones.gd checks the same flags for its part).

const S := preload("res://scripts/level/layout/spread.gd")
const Live := preload("res://scripts/level/sky/sky_polish.gd")
const LatePolish := preload("res://scripts/level/areas/w_skyzones_polish.gd")

## the walled junkyard: against the hint-sign side of the yard, a step past the launch crank (final (7.5, 0, 131.5))
const BOARD := Vector3(9.6, 0.0, 128.4)
## Pier B (final x 80..96, z -16..0, top 4): its quiet west side, left of where the rail from Pier A lands (85, -2.5)
const CARDS := Vector3(82.2, 4.0, -6.2)
## the dish deck (final x 16..24, z -52..-44, top 20): the west railing, clear of the cranks and the dish
const RADIO := Vector3(16.75, 20.0, -48.2)

## the rails out to Pier B (from Pier A) and Pier C (from Pier B), where they start; the spire catwalk's bridge
const RAIL_B := Vector3(74.0, 0.45, 18.0)
const RAIL_C := Vector3(90.0, 4.45, -15.0)
const SPIRE_BRIDGE := Vector3(23.2, 20.0, -51.2)

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return S.on() and not args().has("--no-sky-polish")
static func fight_on() -> bool: return on() and not args().has("--no-sky-fight-polish")
static func finds_on() -> bool: return on() and not args().has("--no-sky-discoveries")

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

static func build(L) -> void:
	if not on(): return
	var t := _zone(L, "turbines")
	var m := _zone(L, "mast")
	var sky: bool = t.get("driver", "") == "SkyZones"
	if fight_on():
		if sky:
			t.banner_after_clear = true
			t.progress_texts = ["Whack the turbine breakers, keep bots off them (%d of %d online)",
				"Ride the rail out to the next breaker (%d of %d online)", "One turbine left (%d of %d online)"]
			# the late polish's "one spinning, the next breaker's out on the far pier, ride the rail" covers it
			# the far breakers' beacons start where the rails out to their piers do
			var sws: Array = t.switches
			if sws.size() == 3: sws[1].via = [RAIL_B]; sws[2].via = [RAIL_B, RAIL_C]
			var d := _zone(L, "docks")
			if LatePolish.on() and d.has("clear_lines"):
				d.clear_lines = (d.clear_lines as Array).filter(func(l): return l != "sky_docks_clear_1")
		if m.get("driver", "") == "SkyZones" and (m.get("switches", []) as Array).size() == 3:
			# (not later: the first crank's squad would land on top of them, and the deck fight would be harder)
			m.first_wave_cue = "sky_mast_dish_1"; m.first_wave_delay = 3.2     # the line is 4.0 s
			m.guards_wait_cue = true
			m.progress_texts = ["Turn the two deck cranks and the fine-tune crank up the spire (%d of %d)",
				"Relay dish: %d of %d cranks turned", "One crank left (%d of %d)"]
			m.progress_last = { 2: "Climb the spire catwalk to the lookout's fine-tune crank (%d of %d)" }
			# the fine-tune crank's beacon starts on the catwalk bridge, in the deck railings' north-east gap
			(m.switches[2] as Dictionary).via = [SPIRE_BRIDGE]
	var live: Node3D = Live.new(); live.name = "SkyPolish"
	if finds_on():
		live.board_at = BOARD; live.board_yaw = -2.2        # faces the crank and the yard's middle
		if L.islands.has("pier_b"): live.cards_at = CARDS; live.cards_yaw = PI / 2
		if L.islands.has("dish_deck"): live.radio_at = RADIO; live.radio_yaw = PI / 2      # faces the deck
	if sky:
		var sws: Array = t.get("switches", [])
		for i in sws.size():
			# beside the breaker, on the side away from its turbine tower
			live.gulls.append([sws[i].pos + Vector3(-1.4, 0.0, 0.7), 0.6 + i * 1.7])
	L.add_child(live)
	L.debug_spots["skp_board"] = [Vector3(3.0, 0.1, 125.0), 0.75]
	L.debug_spots["skp_cards"] = [Vector3(88.0, 4.1, -1.5), -2.45]
	L.debug_spots["skp_radio"] = [Vector3(21.6, 20.1, -44.8), -2.0]
	L.debug_spots["skp_t1"] = [Vector3(68.0, 0.1, 41.5), 1.85]
