extends RefCounted
## The junkyard opening, polished (the first minutes of the game; final world coordinates, after the Spread
## pass). Builds the still parts and hands the live ones to scripts/level/junkyard/junk_opening.gd:
##   First fight (`--no-junk-fight-polish`)  the yard fight opens with a lone Scrap Roller (learn its tell and the
##                         wrench on one bot), then two, then two and a Tin Hornet (was 2 / 3 / 2 + hornet); the
##                         first wave drops in as Dodger calls "bots incoming" instead of during his first line. The
##                         live node teaches the roller's red ring and the blaster (for the hornet) right when
##                         they first matter.
##   Discoveries (`--no-junk-discoveries`)   two optional finds at Scrapline Halt, right outside the gate:
##                         Lucky Clank, a sulking capsule machine tucked behind the stalled tram (wrench it three
##                         times for a jackpot), and a lunch stash on the stalled tram's roof (mail sacks make the
##                         step up, a double jump the rest).
##   Plaza reveal (`--no-plaza-reveal`)   the first leap over the Scrapline gap (or the cable ride past it) after
##                         Dodger is flying: slow motion, the camera opens up, the plaza theme cuts in with a
##                         sting and a beam of the broadcast stands up from the Signal Mast, so the plaza, the
##                         city and the long-term goal all show at once.
## `--no-junk-polish` turns all of it off.

const M := preload("res://scripts/mats.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const Live := preload("res://scripts/level/junkyard/junk_opening.gd")

## the stalled tram on the halt's siding (w_routes.gd _scrapline: collider centre (9, 1.5, 102), 2.6 x 3 x 8)
const TRAM_ROOF := Rect2(7.7, 98.0, 2.6, 8.0)
const TRAM_TOP := 3.0
const STEP := Vector3(11.0, 0.0, 104.6)       # the mail sacks against the tram's east side
const STEP_SIZE := Vector3(1.4, 1.3, 1.8)
const CLANK := Vector3(13.4, 0.0, 101.4)      # Lucky Clank, between the tram and the east fence

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return S.on() and not args().has("--no-junk-polish")
static func fight_on() -> bool: return on() and not args().has("--no-junk-fight-polish")
static func finds_on() -> bool: return on() and not args().has("--no-junk-discoveries")
static func reveal_on() -> bool: return on() and not args().has("--no-plaza-reveal")

static func build(L) -> void:
	if not on(): return
	if fight_on():
		for z in L.zones:
			if z.id == "junkyard":
				z.waves = [{ roller = 1 }, { roller = 2 }, { roller = 2, hornet = 1 }]
				# the first bots drop in just as Dodger calls them ("...bots incoming. Use the wrench!")
				z.first_wave_cue = "sky_junk_found_3"
				z.first_wave_delay = 0.9
	# Dodger's directions out of the gate predate the viaduct ("across the pads"): the live node says the
	# route as it is now, once the launch lines are over
	for z in L.zones:
		if z.id == "dodger_launch": z.clear_lines = (z.clear_lines as Array).filter(func(l): return l != "sky_dodger_up_3")
	var live: Node3D = Live.new(); live.name = "JunkOpening"
	live.fight = fight_on(); live.reveal = reveal_on()
	if finds_on():
		_tram_roof(L, live)
		live.clank_at = CLANK; live.clank_yaw = -PI / 2
	L.add_child(live)
	L.debug_spots["tram_roof"] = [Vector3(11.8, 0.1, 109.0), PI]   # behind the sacks, the tram left, Lucky Clank right
	L.debug_spots["gap"] = [Vector3(0.5, 0.1, 76.0), PI]
	L.debug_spots["gap_far"] = [Vector3(0.0, 0.1, 65.0), PI]   # just across: standing here starts the reveal (shots)

## the step and the stash on the stalled tram's roof (the crates come from the crates system)
static func _tram_roof(L, live) -> void:
	var sack := M.cloth(Color(0.62, 0.55, 0.4))
	L.box(STEP + Vector3(0, STEP_SIZE.y / 2, 0), STEP_SIZE, sack)
	# a lumpier top: two sacks slumped on the pile (no colliders; the box is the footing)
	var bm := SphereMesh.new(); bm.radius = 0.45; bm.height = 0.6; bm.radial_segments = 10; bm.rings = 5
	for o in [Vector3(-0.2, 0.0, -0.45), Vector3(0.25, 0.0, 0.4)]:
		var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = sack
		mi.position = STEP + o + Vector3(0, STEP_SIZE.y - 0.12, 0); mi.scale = Vector3(1.3, 0.55, 1.0); L.add_child(mi)
	L.crate_spots.append(Vector3(8.7, TRAM_TOP, 100.2))
	L.crate_spots.append(Vector3(9.3, TRAM_TOP, 103.4))
	live.roof = Rect2(TRAM_ROOF.position.x - 0.3, TRAM_ROOF.position.y, TRAM_ROOF.size.x + 0.6, TRAM_ROOF.size.y)
	live.roof_y = TRAM_TOP

## --traverse cases: the mail sacks and the jump onto the tram roof
static func traversal_cases(moves: Dictionary) -> Dictionary:
	if not (S.on() and not args().has("--no-junk-polish") and not args().has("--no-junk-discoveries")): return {}
	return {
		tram_sacks = [Vector3(13.4, 0.1, 104.6), -PI / 2, moves.sj, 1.3, Rect2(10.4, 103.8, 1.2, 1.6), true],
		tram_roof = [Vector3(11.2, 1.4, 104.6), -PI / 2, moves.dj_short, 3.0, Rect2(7.8, 101.5, 2.4, 4.4), true],
	}
