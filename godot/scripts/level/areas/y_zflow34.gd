extends RefCounted
## Level 1 pacing pass (2026-12-05, "flow34"). Final world coordinates; runs last of the y_ files, after the encounter
## mixes, the late flow and the story beats, whose data it keeps.
## Measuring (debug only, systems/flow34.gd): the per-zone tables `--flow-pace` uses for a first playthrough, as level
## metas: flow_fight (s per fight / activate zone, `--enemy-test=zone --et-bot --et-weak`, Normal), flow_piece (s per
## set piece), flow_ride (s added to a trip), flow_from / flow_skip_via (where a trip really starts after a ride).
## Pacing changes (each has its own flag; `--no-flow34` turns every one off):
##   row       CONTAINER ROW, TIGHTER  the last fight before the Crane Bot was the longest in the level by far (weak
##             autoplayer, Normal: 140 s, 22 bots, about 2.7 hulls lost and a knockout or two; every other fight 28-78 s)
##             and came straight after the pylon, the dish and Hold the Gate. Its middle wave (a Work Crew and two
##             rollers, the second crew of the fight) is cut, and the final wave loses the two rollers that rushed out
##             ahead of its crew (9 bots at once was where a weak player lost his hull): the magnet opener, the breather,
##             the smelter half, then the final wave (still the biggest; its marks, roar and pit stop unchanged).
##             `--no-f34-row`
##   notice    THE FOREMAN'S NOTICE, NOT LOST  the plaza's clear talk (four lines, ~12 s) was still going when a player
##             heading straight east reached the Freight Gangway, so the notice beat (story30: the first time anyone
##             says "the Foreman") waited for quiet, the drum chase started, and the beat went stale for good. Now the
##             notice also waits while a set piece runs (story_beats.gd `wait_setpiece`), and it can still fire on the
##             walk back across the plaza from the cargo lift to the lantern bridge (`also_at`, in sight of the board)
##             until the terrace is done. `--no-f34-notice`
##   bosstips  (systems/teach.gd) general tips (prio 2+, e.g. teach27's rivet-glint card) wait while a boss bar is up:
##             the Relay Pylon had the Chief's call, his daze, his panel and the glint card inside 30 s; the glint card
##             now comes at Hold the Gate, where the next Work Crew is. `--no-f34-bosstips`
##   arrival   (story.gd) a fight waiting for one of its own arrival lines moves them to the front of the voice queue
##             when more than 8 s of older talk is ahead (the Relay Pylon's lines ran 11-20 s late behind the mast
##             climb's and the gust lines, and the fight started on its cue cap). `--no-f34-arrival`
##   latch     (systems/story_beats.gd) a story beat Vesk walks past while the cast is talking stays due a little way on
##             (2.5 x its radius, at least 18 m) and fires when the talk ends: in the paced runs the haul (a cutscene,
##             r 6 m on the promenade, under the gardens' clear lines) and the terrace chatter were lost now and then
##             by a player heading straight on. `--no-f34-latch`
##   haul      the haul cutscene (THE HAUL) can also fire at the promenade's hook end or the cable-car station, so the
##             story's "they're packing the city" beat is not lost between the gardens' talk and the cableway
##             skirmish. `--no-f34-haul`

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if args().has("--no-flow34"): return false
	return part == "" or not args().has("--no-f34-" + part)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

## the Row as y_late_flow.gd left it (another pass may have changed it since: then hands off)
const ROW_L20 := [{ roller = 2, plated = 2 }, { crew = 1, roller = 2 }, { roller = 1, hornet = 2, hoarder = 1 },
	{ roller = 2, crew = 1, hornet = 2, welder = 1, patch = 1 }]

static func _kinds(w: Array) -> String:
	return str(w.map(func(x: Dictionary):
		var d := x.duplicate(); d.erase("at"); d.erase("at_mirror"); return d))

const NOTICE_AGAIN := Vector3(12.0, 0.0, 24.0)

static func build(L) -> void:
	_flow_data(L)
	if not on(): return
	if on("notice"): _notice(L)
	if on("haul"): _haul(L)
	var row := _zone(L, "yard_row")
	if on("row") and not row.is_empty() and _kinds(row.get("waves", [])) == _kinds(ROW_L20):
		var w: Array = (row.waves as Array).duplicate()
		w.remove_at(1)
		# the final wave without the two rollers that rushed out ahead of the crew: the crew, two hornets, the welder
		# and the Patch Drone (7 at once, still the biggest wave; with the rollers it was 9 and where the hull went)
		var last: Dictionary = (w[2] as Dictionary).duplicate()
		if int(last.get("roller", 0)) == 2 and (last.get("at", []) as Array).size() >= 2:
			last.roller = 0; last.at = (last.at as Array).slice(2)
		w[2] = last
		row.waves = w
		if int(row.get("breather_wave", -1)) == 2: row.breather_wave = 1

static func _notice(L) -> void:
	if not ("story_beats" in L): return
	for b in L.story_beats:
		if b.get("id", "") != "notice" or b.get("before", "") != "sp_drum": continue
		b.before = "terrace"
		# on the walk from the cargo lift's plaza end to the lantern bridge, 13 m from the gangway board (Dodger still
		# zips to that board and reads it, in sight across the plaza)
		b.also_at = [NOTICE_AGAIN]
		b.wait_setpiece = true

## the haul's spot is a 6 m circle on the promenade; the gardens' clear lines and the hook tip run over it, and the
## cableway skirmish follows: it may also fire at the promenade's hook end or the cable-car station (still before the
## mast climb; the cutscene stages its own view of the Freight Approach)
const HAUL_AGAIN := [Vector3(-51.0, 8.8, -38.0), Vector3(-25.0, 6.6, -40.3)]
static func _haul(L) -> void:
	if not ("story_beats" in L): return
	for b in L.story_beats:
		if b.get("id", "") == "haul" and not b.has("also_at"): b.also_at = HAUL_AGAIN.duplicate()

## measured by flow34 (weak autoplayer, Normal; one run each, the Row four; the boss, 96 s, is not simulated)
static func _flow_data(L) -> void:
	L.set_meta("flow_fight", { junkyard = 29.1, plaza = 71.5, docks = 27.8, turbines = 78.1, terrace = 38.2, gardens = 51.4,
		mast_pylon = 62.1, mast = 65.3, yard_row = 83.1 if on("row") else 116.3 })
	L.set_meta("flow_piece", { sp_drum = 12.0, sp_lift = 40.0, yard_gate = 50.0 })
	L.set_meta("flow_ride", {})
	# the Tow Line set piece rides the cargo lift to the plaza: the walk to the terrace starts at the lift's plaza end
	L.set_meta("flow_from", { terrace = Vector3(25.0, 0.0, 16.0) })
	L.set_meta("flow_skip_via", { terrace = 1 })
