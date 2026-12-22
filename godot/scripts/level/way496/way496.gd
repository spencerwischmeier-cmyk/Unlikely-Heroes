extends RefCounted
## way496 (`--no-way496` restores the old behaviour): the Ping in free roam, with the City Runs in. Found with way496_probe.gd:
##  - UP THERE  a Ping lays no trail to a thing within its 30 m pins. At the Signal Mast those 30 m are straight up: from the ground
##              or the catwalk the Long Line's pad, the radio and the flue washer were pinned overhead with a walk of up to 224 m
##              to them and nothing showing the way. A goal more than UP m over Vesk's head now gets the trail as well as its pin,
##              also when he stands right under it.
##  - BUSY      in the middle of a City Run or a side job, a Ping still laid its dots away to the nearest find. It lays none now
##              (roam499 did this once everything was found); bots and finds nearby are marked as before.
static var on: bool = not OS.get_cmdline_user_args().has("--no-way496")
const UP := 6.0

## the way to `to` is not the straight line it looks like
static func hard(from: Vector3, to: Vector3) -> bool:
	return on and to.y - from.y > UP

## a run is going: its own rings and arrow lead
static func busy() -> bool:
	if not on or Game.main == null: return false
	if load("res://scripts/level/roam496/roam496.gd").running(): return true
	var sj: Node = Game.main.get_node_or_null("SideJobs")
	return sj != null and not (sj.get("run") as Dictionary).is_empty()
