extends RefCounted
## The Dock Plaza and the Cargo Docks, polished for a first-time player (final world coordinates, after the Spread
## pass). Builds the still parts and hands the live ones to scripts/level/plaza/plaza_polish.gd:
##   Fight pacing (`--no-plaza-fight-polish`)  the plaza's first wave drops in as Vesk finishes groaning about his
##                         quiet day, and Pier A's as Dodger finishes his "smash responsibly" line (was: 0.6 s after
##                         arriving, under the talk); once each fight starts the objective says what to do there
##                         ("Clear the bots off ...") instead of "Head out to ..."; the plaza's after-fight banter
##                         that is still queued when the Runaway Drum starts is dropped, so it never talks over
##                         the chase.
##   Discoveries (`--no-plaza-discoveries`)  two optional finds in each area, each remembered in the save:
##                         Plaza: the Tootle Cart, a busker's barrel-organ cart left behind in the panic (wrench it:
##                         a note per hit, the third plays its tune, nearby citizens hop along and the tip hat
##                         pays out), and the clock-gallery lookout (the first time Vesk tops the clock tower the
##                         view opens up toward the docks and Dodger names the districts; a forgotten tip tin).
##                         Docks: the sky-fish weigh-in scale by the fish stall (step on it: the needle spins
##                         past "whale"; a gag every time, a tip the first time) and a stowaway's shelf over the
##                         Gullwing Freight front (fish crates make the step, a double jump the rest; two crates).
## `--no-plaza-polish` turns all of it off.

const M := preload("res://scripts/mats.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const Live := preload("res://scripts/level/plaza/plaza_polish.gd")

## the Tootle Cart: east side of the plaza, just south of the east exit lane, outside the bot spawn ring (r 9.6
## round (0, 30)), the vault approach (x 2..11, z 39..43) and the crate stack by the bank (x 13.8..17.2)
const BUSKER := Vector3(9.8, 0.0, 34.2)
## the clock gallery (plaza.gd GALLERY 12.2 round the tower at (17, 22.5))
const GALLERY := Rect2(13.0, 18.5, 8.0, 8.0)
const GALLERY_Y := 12.2
const TIN := Vector3(20.3, 12.2, 24.1)
## Pier A (x 58..80, z 16..44, railing along z 44): the weigh-in scale west of the fish stall (69.6, 41.6) and the
## dock bot statue (67, 40.2), clear of turbine 1's breaker ring (73.5, 39.5, r 2.8) and the twin container stack
const SCALE := Vector3(64.9, 0.0, 40.4)
## the stowaway's shelf against the south railing over the Gullwing Freight front (63.2, 44.9), and its step
const SHELF := Rect2(59.2, 42.3, 4.6, 1.5)
const SHELF_TOP := 3.0
const STEP := Vector3(64.5, 0.0, 43.05)
const STEP_SIZE := Vector3(1.4, 1.3, 1.5)

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return S.on() and not args().has("--no-plaza-polish")
static func fight_on() -> bool: return on() and not args().has("--no-plaza-fight-polish")
static func finds_on() -> bool: return on() and not args().has("--no-plaza-discoveries")

static func build(L) -> void:
	if not on(): return
	if fight_on():
		for z in L.zones:
			match z.id:
				"plaza":
					z.first_wave_cue = "dock_intro_2"; z.first_wave_delay = 3.2   # the line is 3.6 s
					z.objective_here = "Clear the bots off the Dock Plaza"
				"docks":
					z.first_wave_cue = "cargo_intro"; z.first_wave_delay = 4.4    # the line is 4.8 s
					z.objective_here = "Clear the bots off Pier A"
	var live: Node3D = Live.new(); live.name = "PlazaPolish"
	live.fight = fight_on()
	if finds_on():
		live.busker_at = BUSKER; live.busker_yaw = -1.97   # its pipes face the fountain
		live.gallery = GALLERY; live.gallery_y = GALLERY_Y; live.tin_at = TIN
		live.scale_at = SCALE; live.scale_yaw = PI
		_shelf(L, live)
	L.add_child(live)
	L.debug_spots["pz_busker"] = [Vector3(4.6, 0.1, 31.4), 1.07]
	L.debug_spots["dk_scale"] = [Vector3(67.4, 0.1, 36.0), -0.52]
	L.debug_spots["dk_shelf"] = [Vector3(68.6, 0.1, 37.6), -0.9]   # the shelf ahead-left, the scale right

## the stowaway's shelf: a plank deck on two brackets against the railing, a stack of fish crates as the step
## (the stash on top comes from the crates system)
static func _shelf(L, live) -> void:
	var wood := M.wood(Color(0.78, 0.6, 0.42))
	var dark := M.std(Color(0.2, 0.22, 0.25), 0.6, 0.5)
	var c := SHELF.get_center()
	L.box(Vector3(c.x, SHELF_TOP - 0.1, c.y), Vector3(SHELF.size.x, 0.2, SHELF.size.y), wood)
	for x in [SHELF.position.x + 0.3, SHELF.end.x - 0.3]:
		L.box(Vector3(x, (SHELF_TOP - 0.2) / 2.0, SHELF.end.y - 0.15), Vector3(0.16, SHELF_TOP - 0.2, 0.16), dark, false)
		L.box(Vector3(x, SHELF_TOP - 0.6, c.y), Vector3(0.12, 0.12, SHELF.size.y - 0.2), dark, false)
	var crate := M.paint(Color(0.2, 0.45, 0.72))
	L.box(STEP + Vector3(0, STEP_SIZE.y / 2, 0), STEP_SIZE, crate)
	# a lid slat and a smaller crate on top, so the stack reads as crates (no colliders: the box is the footing)
	L.box(STEP + Vector3(0, STEP_SIZE.y + 0.02, 0), Vector3(STEP_SIZE.x + 0.06, 0.05, STEP_SIZE.z + 0.06), wood, false)
	L.box(STEP + Vector3(0.15, STEP_SIZE.y + 0.3, -0.3), Vector3(0.7, 0.5, 0.6), M.paint(Color(0.88, 0.42, 0.18)), false)
	L.crate_spots.append(Vector3(SHELF.position.x + 0.9, SHELF_TOP, c.y))
	L.crate_spots.append(Vector3(SHELF.position.x + 2.1, SHELF_TOP, c.y - 0.1))
	live.shelf = Rect2(SHELF.position.x, SHELF.position.y - 0.3, SHELF.size.x, SHELF.size.y + 0.3)
	live.shelf_y = SHELF_TOP

## --traverse cases: onto the fish crates, and the double jump onto the shelf
static func traversal_cases(moves: Dictionary) -> Dictionary:
	if not (S.on() and not args().has("--no-plaza-polish") and not args().has("--no-plaza-discoveries")): return {}
	return {
		dk_shelf_step = [Vector3(66.9, 0.1, 43.0), -PI / 2, moves.sj, 1.3, Rect2(63.9, 42.4, 1.2, 1.3), true],
		dk_shelf = [Vector3(64.7, 1.4, 43.05), -PI / 2, moves.dj_short, 3.0, Rect2(59.4, 42.4, 3.8, 1.3), true],
	}
