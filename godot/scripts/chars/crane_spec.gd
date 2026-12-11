extends RefCounted
## Crane Bot spec (boss33, 2026-12-05): the per-level data for a Crane Bot fight, so the same boss code runs the
## level 1 Crane Bot (Skyharbor) and, later, the level 12 Crane Bot Mk II (Skyharbor: Night Shift) without
## Skyharbor-only values baked into cranebot.gd. cranebot.gd reads `spec` in spawn(); story.gd / the enemy test
## may set `boss.spec = CraneSpec.mk2()` (or any edited copy) before spawning.
##   skyharbor()  the level 1 fight: the plan's moves (magnet slam + crates, rivet fan, roller crew, jib rip at
##                50%, jib sweep, track-rail grind to the cab), the yard's own machinery, Dodger's ping and the
##                Overtime / Live Deck last stand. No blast shutters, rivet buzzers or Patch Drones (boss33 focus:
##                they are kept for the Mk II, so the rematch has somewhere to go).
##   mk2()        a starting point for level 12: everything on, faster sweeps, a shorter grind window, more health,
##                floodlights / plating switches (read by whoever builds the Mk II look; nothing reads them yet).
##   legacy()     the fight exactly as it was before boss33 (`--no-boss33`, or `--no-boss33-focus` for the kit).
## Teaching knobs (boss33): teach_sweeps / teach_spin (the first sweeps after the rip are slower and call the jump),
## grind_window (after a sweep the jib sticks in the deck and the track rail lights up for this long).

const KIT_ALL := ["magnets", "counterweight", "short", "ping", "shutters", "buzzers", "patch"]

var id := "skyharbor"
var name := "CRANE BOT"
var hp := 200.0
var rip_at := 0.5              # fraction of health where it tears its jib off
var crew_at := 0.75            # phase 1 calls its roller crew below this
var cab_strike := 24.0         # damage when Vesk grinds the track rail up into the cab
var cab_stun := 3.0
var slam_tell := 1.85          # magnet slam: seconds the red ring tracks Vesk (divided by the phase speed)
var fan_n := [5, 7]            # rivets per volley (phase 1, phase 2)
var crew_n := [2, 3]           # rollers per call (normal, last quarter)
var sweep_spin := 3.1          # jib sweep top speed (rad/s), and in the last quarter
var sweep_spin_angry := 3.5
var sweep_laps := 1.0          # turns per sweep, and in the last quarter
var sweep_laps_angry := 1.5
var kit: Array = KIT_ALL.duplicate()   # finale kit parts (crane_finale.gd) this level uses
var kit_hint_late := false    # boss33 focus: the "turn the yard on it" toast waits until the first slam has landed
var live_deck := true          # Overtime / Live Deck last stand (crane_polish.gd); off: quake stomp instead
var teach_sweeps := 0          # boss33 sweep teach: this many sweeps after the rip are teaching laps
var teach_spin := 2.1
var grind_window := 0.0        # boss33 grind window: the jib sticks after a sweep and the rail calls (0: off)
var floodlights := false       # Mk II look (level 12)
var plating := false
var eye_col := Color(1, 0.16, 0.16)
var dmg_mult := 1.0            # hard249: extra damage on Vesk while this boss's curve row is in force (gentle38)
var idle_gap := 1.0            # hard249: scales the breather between attacks (lower = the crane attacks more often)

static func legacy() -> RefCounted:
	var s = new()
	s.id = "legacy"
	return s

static func skyharbor() -> RefCounted:
	var s = new()
	s.kit = ["magnets", "counterweight", "short", "ping"]
	s.kit_hint_late = true
	s.teach_sweeps = 2
	s.grind_window = 3.2
	return hard249(s)

## hard249 (Spencer 2026-12-11: "make the crane boss about 20% more challenging"). Level 1's Crane Bot on Normal and
## Spicy: 20% more health, shorter breathers between attacks, a slightly quicker magnet-slam tell (still longer than
## the Mk II's), one more rivet in the phase 1 fan and a slightly faster jib sweep,
## and 15% more damage per hit on Vesk (level 1's curve row for the fight: 0.7 -> about 0.8). The teaching sweeps, the grind
## window and every tell stay. Relaxed keeps the old numbers. `--no-hard249` turns it off.
static func hard249(s: RefCounted) -> RefCounted:
	if OS.get_cmdline_user_args().has("--no-hard249") or Game.difficulty <= 0: return s
	s.hp = 240.0
	s.idle_gap = 0.8
	s.dmg_mult = 1.15
	s.slam_tell = 1.7
	s.fan_n = [6, 7]
	s.sweep_spin = 3.3; s.sweep_spin_angry = 3.6
	return s

static func mk2() -> RefCounted:
	var s = new()
	s.id = "mk2"; s.name = "CRANE BOT MK II"
	s.hp = 280.0
	s.slam_tell = 1.6
	s.sweep_spin = 3.5; s.sweep_spin_angry = 3.9
	s.teach_sweeps = 0
	s.grind_window = 2.2
	s.floodlights = true; s.plating = true
	return s

## A spec by name ("skyharbor", "mk2", "legacy"); unknown names get level 1.
static func by_id(id_: String) -> RefCounted:
	match id_:
		"mk2": return mk2()
		"legacy": return legacy()
	return skyharbor()

func has_part(p: String) -> bool:
	return kit.has(p)

## The spec a fight gets when nobody set one: level 1, with the boss33 flags applied.
## `--no-boss33` (master): legacy(); `--no-boss33-focus`: the full finale kit again; `--no-boss33-sweep`: no teaching
## sweeps; `--no-boss33-grind`: no grind window.
static func default_spec() -> RefCounted:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-boss33"): return legacy()
	return apply_flags(skyharbor())

static func apply_flags(s: RefCounted) -> RefCounted:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-boss33"):
		var l = legacy(); l.id = s.id; l.name = s.name; l.hp = s.hp
		return l
	if a.has("--no-boss33-focus"): s.kit = KIT_ALL.duplicate(); s.kit_hint_late = false
	if a.has("--no-boss33-sweep"): s.teach_sweeps = 0
	if a.has("--no-boss33-grind"): s.grind_window = 0.0
	return s
