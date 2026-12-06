extends RefCounted
## Beta pass 7 fixes (fix65), final world coordinates, level 1 only. `--no-fix65` turns all of it off.
##  - Two checkpoints sat next to a drop, so Vesk re-fell within seconds of every respawn: the Market Terrace
##    one (tier 4, 1 m from its west edge) and the Roof Gardens promenade one (3 m from the open north end).
##    Each moves a few metres onto safe deck and carries a `yaw`, so a respawn faces along the route
##    (east along tier 4 to the chimney pillars, north along the promenade to the hook swing).
##  - Stale voice lines: when the Crane Bot intro starts, lines still queued from earlier zones (the Container
##    Row "pit stop" line and the like) are dropped so they cannot talk over the cutscene or the roar.
## (the mast_relay_click copy cap is in snd.gd MAX_INST)

## [checkpoint now near, new position, respawn yaw]
const MOVES := [
	[Vector3(-76, 4.1, -18), Vector3(-76, 4.1, -21), PI / 2],
	[Vector3(-53, 8.9, -37), Vector3(-53, 8.9, -31), PI],
]
static var _yaw_set := false

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fix65")

static func build(L) -> void:
	if not on(): return
	for a in OS.get_cmdline_user_args():     # stills: --at=fix65_terrace / --at=fix65_gardens (a respawn there)
		if a.begins_with("--at=fix65_"):
			var m: Array = MOVES[0] if a.ends_with("terrace") else MOVES[1]
			L.start_pos = m[1]; L.start_yaw = m[2]
	var dbg := OS.get_cmdline_user_args().has("--fix65-log")
	for m in MOVES:
		var hit := false
		for c in L.checkpoints:
			if Vector2(c.pos.x - m[0].x, c.pos.z - m[0].z).length() < 2.0 and absf(c.pos.y - m[0].y) < 0.7:
				c.pos = m[1]; c["yaw"] = m[2]; hit = true; break
		if dbg: print("[fix65] checkpoint %s -> %s: %s" % [m[0], m[1], "moved" if hit else "NOT FOUND"])

## player.gd calls this when Vesk touches a checkpoint: a respawn there faces the route
static func cp_yaw(p, c: Dictionary) -> void:
	if not on(): return
	if c.has("yaw"): p.respawn_yaw = c.yaw; _yaw_set = true
	elif _yaw_set: p.respawn_yaw = NAN; _yaw_set = false

## the Crane Bot intro begins: drop queued lines that are stale now
static func drop_stale(z: Dictionary) -> void:
	if not on(): return
	var keep: Array = z.get("enter_lines", [])
	var q: Array = Snd.voice_queue
	var dropped := []
	for id in q.duplicate():
		if keep.has(id) or String(id).begins_with("boss") or String(id).begins_with("crane"): continue
		q.erase(id); dropped.append(id)
	if OS.get_cmdline_user_args().has("--fix65-log") and not dropped.is_empty(): print("[fix65] stale lines dropped at the boss intro: ", dropped)
