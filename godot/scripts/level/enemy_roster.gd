extends RefCounted
## foes41 (2026-12-05): which enemy types a level may field, from a per-level data table, so each planet brings its
## own few bots and the rest wait for later levels. `--no-foes41` turns it off (every type spawns as written).
## Each level may have res://scripts/level/rosters/<Game.data.level>.gd with a `const ROSTER := {...}`:
##   allowed  kinds main.spawn_bot() may spawn as asked (roller, plated, hornet, crew, chief, welder, patch, hoarder)
##   subs     kind -> kind for any other kind asked for (one bot for one bot, so wave sizes, drop marks, pacing and
##            the difficulty curve's trims stay as they were); "" spawns nothing in its place
##   zones    zone id -> { kind: kind } overrides `subs` while that story zone's fight runs
## Every spawn path goes through main.spawn_bot() (zone waves, switch-guard squads, area files' waves, the Crew
## Chief's squad, route skirmishes, side jobs, the gate set piece, ambushes), so area files need no hand edits.
## The boss kits ask pick("patch") before calling a Patch Drone (crane_finale.gd, chief_kit.gd).
## A level without a roster file fields every type. The scripts, models, sounds and tests of the types a level
## leaves out stay as they are, ready for later planets.
## Forcing every type: `--foes41-all`, or set `force_all` (the enemy test's welder / patch / hoarder modes and
## `--et-all-foes` do; the combat lab does). `--foes41-log` prints each substitution.

const DIR := "res://scripts/level/rosters/"

static var force_all := false
static var _level := "~"
static var _roster := {}

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()

static func on() -> bool:
	return not force_all and not args().has("--no-foes41") and not args().has("--foes41-all")

static func roster() -> Dictionary:
	var lv: String = String(Game.data.get("level", "")) if Game.data else ""
	if lv == _level: return _roster
	_level = lv; _roster = {}
	var path := DIR + lv + ".gd"
	if lv != "" and ResourceLoader.exists(path):
		var r = (load(path) as Script).get_script_constant_map().get("ROSTER", {})
		if r is Dictionary: _roster = r
	return _roster

## True when the level fields this kind (always true with the roster off or no roster file).
static func allowed(kind: String) -> bool:
	if not on(): return true
	var r := roster()
	return r.is_empty() or (r.get("allowed", []) as Array).has(kind)

## The kind to spawn when `kind` is asked for ("" = nothing). `zone_id` defaults to the story zone fighting now.
static func pick(kind: String, zone_id := "~") -> String:
	if allowed(kind): return kind
	var r := roster()
	if zone_id == "~": zone_id = Game.story.current_id() if Game.story and Game.story.get("active") else ""
	var zs: Dictionary = r.get("zones", {}).get(zone_id, {})
	var out: String = String(zs[kind]) if zs.has(kind) else String(r.get("subs", {}).get(kind, kind))
	if args().has("--foes41-log"): print("[foes41] %s -> %s (zone %s)" % [kind, out if out != "" else "nothing", zone_id])
	return out
