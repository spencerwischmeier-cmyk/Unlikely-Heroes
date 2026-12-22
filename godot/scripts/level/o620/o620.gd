extends RefCounted
## o620 (2026-12-22, `--no-o620` = off): what the crowd's scripts spend on people who do nothing.
## A quarter to nearly all of the crowd stands still more than 76 m from Vesk (21 of 80 in the plaza, 76 of 80 in the yard).
## crowd.gd already left them alone for 4-7 frames at a time, but it and every script after it still went through all of them
## each frame. crowd.gd now sorts everyone once a frame into _awake (stepped this frame) and _rest (left alone), and the
## others go through _awake only:
##   crowd256     people who left its range were let go again every frame; once is enough
##   farlife360   resting people only need their quarter-rate animation step: looked at every 4th frame, the time kept by a
##                clock. Within 20 m of Vesk crowd256 has the feet, so the ground speed is taken from it on the way out,
##                and people standing still need none. crowd256 reads the floor height straight from the grid
##   life107      hidden people past 58 m are looked at every 4-7 frames, as shown ones already were
##   life48/70/102   the same for anything past 72 m
##   crowd.gd     the pass that keeps people out of each other only looks round those with somebody within 2 m; a walker's grid
##                cell is worked out once, not twice; crowd506's question starts with the cheapest answer
##   calm172      who stands too close: positions side by side in one array, a quick no before the full test
##   crowd123     the ten-times-a-second look for people by the lens goes through _awake
## Nobody moves, turns or plays anything else than before. `--o620-check` works out the old answer beside the new one.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-o620")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o620-check")

static var _n := {}
static var _t := 0

## (--o620-check) `same`: the old way gives the same
static func count(what: String, same: bool) -> void:
	var c: Array = _n.get_or_add(what, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	var now := Time.get_ticks_msec()
	if now - _t > 10000:
		_t = now
		print("[o620-check] ", ", ".join(_n.keys().map(func(k): return "%s %d of %d differ" % [k, _n[k][1], _n[k][0]])))

## the crowd's people worth looking at this frame. A lens far from Vesk (a set piece) may look at a resting one: everyone
static func awake(crowd: Node) -> Array:
	return crowd._awake if ON and not crowd.paused else crowd.people

## crowd.gd _separate_grid: 1 for everyone who has somebody else within REACH m in x and in z, whatever the floor. It pushes
## people apart under 0.75 m; the rest is room for who gets moved during the pass. In order of x, each looks at the next few only
const REACH := 1.9
static func close(people: Array) -> PackedByteArray:
	var out := PackedByteArray(); out.resize(people.size())
	var order := PackedInt64Array()
	var at := PackedVector3Array(); at.resize(people.size())
	for i in people.size():
		var p: Dictionary = people[i]
		if not p.active or p.state == "gone": continue
		var q: Vector3 = p.pos
		at[i] = q
		order.append((int((q.x + 4096.0) * 1024.0) << 12) | i)
	order.sort()
	var n := order.size()
	for k in n:
		var i := order[k] & 4095
		var a := at[i]
		for m in range(k + 1, n):
			var j := order[m] & 4095
			var b := at[j]
			if b.x - a.x > REACH: break
			if absf(b.z - a.z) < REACH: out[i] = 1; out[j] = 1
	return out

static func check_alone(people: Array, i: int, alone: bool) -> void:
	if not alone: return
	var a: Dictionary = people[i]
	for j in range(i + 1, people.size()):
		var b: Dictionary = people[j]
		if b.active and b.layer == a.layer and b.state != "gone" and b.state != "board" and Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z).length() < 0.75: count("alone", false); return
	count("alone", true)
