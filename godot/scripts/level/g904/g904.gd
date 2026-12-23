extends RefCounted
## g904 (`--no-g904` = as before; PC only): the Market Terrace's three stairs up close.
##   kind    a stair changed floor halfway up (sandstone below, red tiles above), because each step took the floor of the
##           deck nearest in height. Now a stair is laid in one floor from the bottom to the top
##   clear   an ivy with its stem grew out of the middle of the steps to the upper terrace: the dressing took the steps for a
##           wall. What look46 puts on a stair is left out (the random draws stay, so nothing else moves)
##   ledge   two of the cliff's rocks came up through the top step of the bazaar stairs. They end beside the steps now
##   string  the square's lantern string ended in the air over those stairs, its last lantern at face height. It is tied to
##           the basket winch's post now
##   shoe    the railings' posts ended bare on the paving: a low brass shoe, like the ones the stall posts have
## No colliders, no random draws.
const Device := preload("res://scripts/device.gd")
const G811 := preload("res://scripts/level/g811/g811.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g904") and Device.tier() == "pc" and not Device.lite()

const SPREAD := Vector3(-30, 0, 0)      # terrace_layout.gd's coordinates to the finished level's
## the stairs in the finished level: [their box, up to just under the deck they lead to, ground.gd's floor name]
const STAIRS := [
	[AABB(Vector3(-108.1, -0.6, 29.9), Vector3(2.7, 4.1, 7.9)), "SAND"],       # the bazaar up to the terrace
	[AABB(Vector3(-110.1, 3.0, 17.1), Vector3(2.6, 4.7, 10.2)), "TERRA"],      # the terrace up to the houses
	[AABB(Vector3(-92.05, 1.8, 25.2), Vector3(3.75, 1.7, 2.4)), "TERRA"],      # the spice row up to the terrace
]

## the floor of the stair that p lies in (one of `kinds`, by name), or `otherwise`
static func kind(p: Vector3, kinds: Dictionary, otherwise: int) -> int:
	if ON:
		for s in STAIRS: if (s[0] as AABB).has_point(p): return kinds[s[1]]
	return otherwise

## true for a thing at p that would stand on a stair's steps (what grows on its sides may stay)
static func on_steps(p: Vector3) -> bool:
	if not ON: return false
	for s in STAIRS:
		var b: AABB = s[0]
		b.size.y += 1.5
		if b.grow(-0.25).has_point(p): return true
	return false

## the place and width of a cliff rock at p (layout coordinates, `size` big), as [x, width]: one that comes up through the
## top step of the bazaar stairs ends beside them instead. Its top stays right under the deck's brass edge
static func ledge(p: Vector3, size: Vector3) -> Array:
	var b: AABB = STAIRS[0][0]
	var q := p + SPREAD
	if not ON or q.y + size.y * 0.5 < 3.4 or q.y > 3.6 or q.z < b.position.z or q.z > b.end.z: return [p.x, size.x]
	var from := q.x - size.x * 0.5; var to := q.x + size.x * 0.5
	if to < b.position.x or from > b.end.x: return [p.x, size.x]
	if b.position.x - from > to - b.end.x: to = b.position.x + 0.2
	else: from = b.end.x - 0.2
	return [(from + to) * 0.5 - SPREAD.x, maxf(to - from, 0.6)]

## where the string of lanterns from the mast by the bazaar stairs ends (layout coordinates)
static func string_end(before: Vector3) -> Vector3:
	return Vector3(-79.21, 6.9, 29.61) if ON else before

## the shoe of a railing's post of radius r standing at `pos`: g811's, half as high
static func shoe(TK, pos: Vector3, r: float) -> void:
	if ON: G811.foot(TK, pos, r, 0.6)
