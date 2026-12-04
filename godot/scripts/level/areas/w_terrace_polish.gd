extends RefCounted
## The Market Terrace and the Roof Gardens, polished for a first-time player (final world coordinates, after the
## Spread pass and the set pieces). Changes the two story zones and hands the live parts to
## scripts/level/terrace/terrace_polish.gd:
##   Fight pacing (`--no-terrace-fight-polish`)
##     - Terrace: with the Tow Line set piece on, the lift ride is already done when the terrace objective comes up,
##       so it says "Head west from the plaza to the Market Terrace" (it repeated "Ride the cargo lift home ...").
##     - each fight's first wave drops in as Dodger finishes his arrival line (was: 0.6 s after arriving, under
##       it), and once it starts the objective says what to do there ("Clear the bots out of ...").
##     - the route tips move to where they are needed: the double-jump tip ("those ledges are too high") plays as
##       the terrace fight ends (it used to play over the fight), the glide tip when Vesk reaches tier 3 at the
##       glide gap (it used to play as the fight ended, before the double jumps), and the hook-swing tip at the
##       promenade's north end (it used to play as the gardens fight ended, 30 m from the hooks).
##   Discoveries (`--no-terrace-discoveries`)  two optional finds per area, each remembered in the save:
##     Terrace: Auntie Cog's steamer between the south-row stalls (wrench it: the lid pops, Vesk eats a dumpling for
##     a hull point, and the tips jar spills) and the giant pepper sack in the Spice Bazaar (land on it: a pepper
##     cloud every time; the first time Vesk sneezes and a coin purse shoots out).
##     Gardens: the topiary roller in the gardens' south-east corner (three wrench hits clip a hedge Scrap Roller
##     into a duck) and the koi feeder in the conservatory dome (step on the pedal: the koi crowd in every time,
##     the first time one flips sprockets out of the pond).
## `--no-terrace-polish` turns all of it off.

const S := preload("res://scripts/level/layout/spread.gd")
const Live := preload("res://scripts/level/terrace/terrace_polish.gd")

## Auntie Cog's steamer: in the gap between the dumpling stall (x -69..-66) and Bolts & Broth (-63.5..-60.5)
const STEAMER := Vector3(-64.75, 0.0, 48.9)
## the pepper sack: in front of the Spice of Life stall's west end, short of the bazaar stairs' rail
const SACK := Vector3(-103.6, 0.0, 33.8)
## the topiary roller: the Roof Gardens' open south-east corner (clear of the beds, the hedges and the lamp)
const TOPIARY := Vector3(-52.6, 8.8, 1.6)
## the koi feeder: south of the conservatory dome's pond (rim r 2.05, planting from r 3.6)
const POND := Vector3(-71.5, 8.8, -43.0)
const FEEDER := Vector3(-71.5, 8.8, -45.65)
## where the moved tips play: tier 3 (the glide gap's edge) and the promenade's north end (the hook chain)
const TIER3 := Rect2(-92.0, -3.0, 14.0, 12.0)
const HOOKS := Rect2(-56.5, -40.5, 7.0, 9.0)

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return S.on() and not args().has("--no-terrace-polish")
static func fight_on() -> bool: return on() and not args().has("--no-terrace-fight-polish")
static func finds_on() -> bool: return on() and not args().has("--no-terrace-discoveries")

static func build(L) -> void:
	if not on() or not L.islands.has("terrace") or not L.islands.has("gardens"): return
	var live: Node3D = Live.new(); live.name = "TerracePolish"
	live.lines = false
	if fight_on():
		var lift := false
		for z in L.zones: if z.id == "sp_lift": lift = true
		for z in L.zones:
			match z.id:
				"terrace":
					if lift: z.objective = "Head west from the plaza to the Market Terrace"
					z.enter_lines = ["terrace_intro"]; z.clear_lines = ["sky_terrace_jump_1"]
					z.first_wave_cue = "terrace_intro"; z.first_wave_delay = 3.3    # the line is 3.7 s
					z.objective_here = "Clear the bots out of the Market Terrace"
				"gardens":
					z.clear_lines = ["sky_gardens_clear_1"]
					z.first_wave_cue = "gardens_intro"; z.first_wave_delay = 3.4    # the line is 3.8 s
					z.objective_here = "Clear the bots off the Roof Gardens"
		live.lines = true
		live.tier3 = TIER3; live.tier3_y = 4.8
		live.hooks = HOOKS; live.hooks_y = 8.8
	if finds_on():
		live.steamer_at = STEAMER; live.steamer_yaw = 0.3
		live.sack_at = SACK
		live.topiary_at = TOPIARY; live.topiary_yaw = -2.55     # faces the pillar landing (north-west)
		live.feeder_at = FEEDER; live.pond_at = POND
	L.add_child(live)
	L.debug_spots["tp_steamer"] = [Vector3(-65.0, 0.1, 45.0), 0.06]
	L.debug_spots["tp_sack"] = [Vector3(-101.0, 0.1, 37.6), -2.54]
	L.debug_spots["tp_topiary"] = [Vector3(-57.6, 8.9, -3.2), 0.81]
	L.debug_spots["tp_koi"] = [Vector3(-68.0, 8.9, -43.0), -2.22]
	for a in args():
		if a.begins_with("--at=tp_") and L.debug_spots.has(a.substr(5)):
			L.start_pos = L.debug_spots[a.substr(5)][0]; L.start_yaw = L.debug_spots[a.substr(5)][1]

## --traverse case: a single jump up onto the pepper sack
static func traversal_cases(_moves: Dictionary) -> Dictionary:
	if not (S.on() and not args().has("--no-terrace-polish") and not args().has("--no-terrace-discoveries")): return {}
	# a short hop: a couple of steps and a jump, letting go of forward early so Vesk stops on the sack's top
	var hop := [[0.0, "move_forward", true], [0.04, "jump", true], [0.25, "move_forward", false], [0.4, "jump", false]]
	return {
		tp_sack = [Vector3(-103.6, 0.1, 36.6), PI, hop, 1.0, Rect2(-104.3, 33.1, 1.4, 1.4), true],
	}
