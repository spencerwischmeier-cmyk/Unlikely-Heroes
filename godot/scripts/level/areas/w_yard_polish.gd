extends RefCounted
## The Relay Pylon (Crew Chief), Hold the Gate and Container Row, polished for a first-time player (final world
## coordinates; runs after w_setpieces.gd). Builds the zone changes and hands the live parts to
## scripts/level/yard/yard_polish.gd:
##   Fight pacing (`--no-yard-fight-polish`)
##     Relay Pylon   the first wave drops as Vesk finishes "Nobody guards the stairs anymore" (was: 0.6 s in,
##                   under Dodger's line); the objective there says what to do; the travel objective out of it
##                   names the lift and the hooks (it said "Turn the dish cranks..." from the pylon onward).
##     Hold the Gate the travel objective no longer reads "Keep the crews behind the line" all the way down the
##                   rail; Dodger's "Gate's jammed!" comes first and the crews wait for it (his "lined up in
##                   threes" line, which used to play over it, comes as the first Work Crew marches in); Grudd's
##                   "update the sign" PA, which was always dropped, plays once things are quiet.
##     Container Row the first wave waits for Grudd's "five-minute break" PA; a breather at the mid-point
##                   (story.gd breather_wave: no straggler overlap into wave 3, a 4.5 s beat, Dodger drops a
##                   repair cell and calls the second half), and the objective there names the arena gate.
##   Discoveries (`--no-yard-discoveries`), each remembered in the save; payouts and lines wait for quiet:
##     Pylon   the lineman's test phone by the cable landing (wrench it: a crossed line, coin return) and the
##             storm-perch lookout off the pylon top (the view swings to the Crane Yard; a forgotten tip tin)
##     Gate    the punch clock on the guard booth (stamps Vesk's card: overtime pay)
##     Row     Unit Forty-Two on his break in a quench tank behind the containers by the arena exit (he bribes
##             you), and the singed suggestion box by the smelter (two whacks)
## `--no-yard-polish` turns all of it off.

const S := preload("res://scripts/level/layout/spread.gd")
const Live := preload("res://scripts/level/yard/yard_polish.gd")

## the pylon deck (final x 43.5..54, z -71..-60.5, top 13): the phone by the cable landing (south-west corner)
const PHONE := Vector3(44.05, 13.0, -61.4)
## mast_build PERCH_P2 in final coordinates (top 24.6)
const PERCH := Rect2(55.4, -73.4, 2.6, 2.6)
const PERCH_Y := 24.6
const ARENA_CRANE := Vector3(0.0, 10.0, -137.0)
## the gate island guard booth (final centre (15.6, -109)): the clock on its south face
const CLOCK := Vector3(15.0, 0.0, -107.55)
## Container Row (final x -58..-30, z -140..-102): the nook between the double container stack and the
## molten trough, by the catwalk to the arena; the suggestion box at the smelter's mouth
const UNIT := Vector3(-36.6, 0.0, -135.4)
const BOX := Vector3(-49.2, 0.0, -133.4)

const GATE_WAVES := [{ roller = 3 }, { crew = 1, welder = 1, patch = 1 }, { roller = 1, plated = 1, hornet = 2 }]

const ROW_WAVES := [{ roller = 3, hornet = 1 }, { crew = 1, roller = 2 }, { hornet = 2, plated = 1, hoarder = 1 }, { crew = 1, hornet = 1, welder = 1, patch = 1 }]

## the waves are still the ones this file was balanced against (another pass may have changed them since)
static func _waves_are(z: Dictionary, w: Array) -> bool:
	return str(z.get("waves", [])) == str(w)

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return S.on() and not args().has("--no-yard-polish")
static func fight_on() -> bool: return on() and not args().has("--no-yard-fight-polish")
static func finds_on() -> bool: return on() and not args().has("--no-yard-discoveries")

static func build(L) -> void:
	if not on(): return
	if fight_on():
		for z in L.zones:
			match z.id:
				"mast_pylon":
					z.first_wave_cue = "sky_mast_pylon_2"; z.first_wave_delay = 2.2   # the line is 2.7 s
					z.objective_here = "Clear Grudd's crew off the relay pylon"
					if _waves_are(z, [{ roller = 2 }, { chief = 1 }]):
						z.waves = [{ roller = 2, hornet = 1 }, { chief = 1 }]      # weak ~0.65 hull -> ~1.0
				"mast":
					if z.get("driver", "") == "SkyZones":
						z.objective_here = z.objective
						z.objective = "Ride the pylon lift up and swing the hooks to the dish deck"
				"yard_gate":
					if z.get("kind", "") == "setpiece":
						z.objective_here = z.objective
						z.objective = "Ride the rail down to the Crane Yard gate"
						# Dodger's "Gate's jammed!" (3.2 s) leads; his look at the crews comes when they do
						z.enter_lines = []
						z.gate_intro = 3.4
						if _waves_are(z, GATE_WAVES):
							z.waves = [{ roller = 3 }, { crew = 1, patch = 1 }, { roller = 1, plated = 1, hornet = 2 }]   # no welder: ~1.8 -> ~0.7
				"yard_row":
					z.first_wave_delay = 4.2           # after the PA starts (6.3 s): lands on "five-minute break"
					z.objective_here = "Clear Container Row to open the arena gate"
					z.breather_wave = 2; z.breather_delay = 4.5
					# with the breather the second half no longer rolls in on a straggler: the final wave gets a
					# second hornet so it still lands as the climax (weak ~1.25 hull -> ~1.6)
					if _waves_are(z, ROW_WAVES):
						z.waves = [ROW_WAVES[0], ROW_WAVES[1], ROW_WAVES[2], { crew = 1, hornet = 2, welder = 1, patch = 1 }]
	var live: Node3D = Live.new(); live.name = "YardPolish"
	live.fight = fight_on()
	if L.islands.has("yard_gate"): live.gate_isl = L.islands.yard_gate
	if finds_on():
		if L.islands.has("mast_pylon"):
			live.phone_at = PHONE; live.phone_yaw = PI / 2       # faces the deck
			live.perch = PERCH; live.perch_y = PERCH_Y; live.perch_look = ARENA_CRANE
		if L.islands.has("yard_row"):
			live.clock_at = CLOCK; live.clock_yaw = 0.0          # faces the island
			live.unit_at = UNIT; live.unit_yaw = PI / 2          # looks toward the arena catwalk
			live.box_at = BOX; live.box_yaw = PI / 2
	L.add_child(live)
	L.debug_spots["yp_phone"] = [Vector3(47.2, 13.1, -66.8), -0.2]
	L.debug_spots["yp_perch"] = [Vector3(52.0, 23.1, -67.0), 2.4]
	L.debug_spots["yp_clock"] = [Vector3(13.0, 0.1, -101.5), 2.8]
	L.debug_spots["yp_unit"] = [Vector3(-33.2, 0.1, -132.6), -1.85]
	L.debug_spots["yp_box"] = [Vector3(-44.0, 0.1, -128.0), -2.37]
