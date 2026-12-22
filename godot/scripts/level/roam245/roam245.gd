extends Node
## roam245: free roam after the level (`--no-roam245` = off). Measured with roam245_probe.gd (`--roam245-probe`): Vesk put in each
## area of a finished save (after the outro, and on Continue) for 10 s: music, liberation leftovers, people, bots, barricades,
## gates, side jobs, finds, Ping, alarms and every line heard. Found, with end242 in:
##  - music calm everywhere; no fires, low lamps, wrecks, live bots, crew barricades or shut gates; all four side jobs startable;
##  - EVACUEES: the panic pass's evacuees (crowd role "evac", which liberation.gd leaves out of the freed crowd on purpose while
##    the level runs) kept hauling luggage to the Pier A shuttle queue and running for it in the plaza and the docks (4 + 14 seen);
##  - PING: the trail only ever leads to the story objective, which is gone after the level, so a Ping in free roam pinned
##    what was within 30 m and never pointed at the washers / page still out there.
## Fixes, existing systems only (no new content):
##  - once the level is done the evacuees stand down: they leave the queue, put their bags away and become ordinary freed
##    citizens of the area they are in (liberation tags them, so they stroll, wave and cheer like the rest); anyone already
##    walking up the bridge boards as before and comes back as a citizen. The shuttle keeps its schedule (panic.gd: "the
##    shuttles keep going").
##  - a Ping with no washer / page within its 30 m reveal lays Dodger's existing trail of dots toward the nearest one still out there
##    (dodger_ping.gd: two hooked lines, the trail target and when to lay it).
const Device := preload("res://scripts/device.gd")
const R495 := preload("res://scripts/level/roam495/roam495.gd")
static var on := not OS.get_cmdline_user_args().has("--no-roam245")

## the level is over (the Crane Bot is down: live or from the save)
static func level_done() -> bool:
	return on and Game.story != null and (bool(Game.story.get("finished")) or Game.is_complete("yard"))

## dodger_ping: a Ping with nothing nearby lays the trail in free roam
static func trail_ok() -> bool:
	if preload("res://scripts/level/jobs496/jobs496.gd").busy(): return false     # jobs496: not away from a running side job
	return level_done() and find_target(Game.player.global_position) != null

## the nearest washer / page still lying about (placed in the world, not picked up); null when one is within the Ping's own
## 30 m reveal (it is pinned already) or none is left
static func find_target(from: Vector3) -> Variant:
	if not level_done() or Game.main == null: return null
	if R495.ON: return R495.ping_target(from)   # roam495: side jobs and finds too
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col == null or not "items" in col: return null
	var best = null
	var bd := INF
	for it in col.items:
		var n = it.get("node")
		if not is_instance_valid(n) or not (n is Node3D) or not (n as Node3D).is_inside_tree() or not (n as Node3D).visible: continue
		var d := (n as Node3D).global_position.distance_to(from)
		if d < bd: bd = d; best = (n as Node3D).global_position
	return best if bd > 30.0 else null

var _done := false
var _crowd: Node = null
var _t := 0.0

func _process(dt: float) -> void:
	if not on or _done: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	if not level_done() or Game.input_locked: return
	if _crowd == null or not is_instance_valid(_crowd):
		_crowd = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if _crowd == null or _crowd.get("ready_") != true: return
	_done = true
	var n := 0
	for p in _crowd.get("people"):
		if p.get("role", "") != "evac": continue
		n += 1
		p.role = "roam"
		if p.get("state", "") == "board": continue          # already on the bridge: boards, comes back later as a citizen
		if _crowd.has_method("_leave_queue"): _crowd.call("_leave_queue", p)
		var lg = p.get("luggage")
		if lg != null and is_instance_valid(lg): (lg as Node3D).visible = false
		if p.get("state", "") in ["walk", "queue", "react"] and (p.node as Node3D).visible and _crowd.has_method("_go"): _crowd.call("_go", p, false)
	if Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--roam245")): print("[roam245] %d evacuees stood down" % n)
