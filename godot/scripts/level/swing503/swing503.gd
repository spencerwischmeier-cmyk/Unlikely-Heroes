extends Node
## swing503 (`--no-swing503` = off; `--swing503-log` prints what it did): falls192's always-up guards get late197's hook-edge rule.
## falls192 put 6 m Vesk-only guards on the Roof Gardens east walkway (x -56..-50, y 8.8): its south end (z -40) and the east lip
## (x -50.1). Hook 4 (-44, 15.3, -40) hangs 6 m out past that east lip, so a jump off the walkway toward it hit an invisible wall in
## mid-air and he pressed the hook from a standstill against it (swing502: gardens apex / airdash v_in 0.3; jdrop stopped dead).
## late197 already has the rule for this: an open edge with a hook out past it (late197.hook_edge: within HOOK_R, not behind the deck)
## gets a CURB (1.1 m: a run off is stopped, a jump to the hook goes over), not a full guard. Here every falls192 guard that stands on
## its floor is walked in late197's STEP; where the edge has a hook out past it (late197.hook_edge, its outward side found as late197
## does: the side without floor) that stretch, if at least late197's MIN_SEG long, becomes a curb of late197's CURB height. The rest
## keeps falls192's guard as it was. Result: the east lip (x -50.1, z -40..-36.7, 3.3 m) is a 1.1 m curb; the south end stays 6 m.
## No other falls192 guard has a hook in reach out past it. Edge probe (swing503_edge.gd, 378 tries each): walk / run / dash / slide
## never fall with it on; every added fall is a jump that left the walkway heading toward hook 4.
const L197 := preload("res://scripts/level/late197/late197.gd")
## only a hook he can take from the edge counts (player.gd HOOK_RANGE, from his chest): without it the rule also read mast hook 3,
## 26 m over the mast landing deck, as a way off that deck's south lip and turned falls192's guard there into a curb
const REACH := 15.0
## and the hook must hang out past the edge, not level with it: with late197's -0.5 m the walkway's south end kept a 1 m curb at its
## east corner (hook 4 is 0.05 m "out" past that line, beside it), and the edge probe's diagonal jumps off the south end went over it
## (32 more falls, none toward the hook). 1 m: past his body's width.
const OUT := 1.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing503")
static var _todo: Array = []    # [StaticBody3D, Vector2 a, Vector2 b, floor y]

var L: Node3D
var log_on := OS.get_cmdline_user_args().has("--swing503-log")
var _q := PhysicsRayQueryParameters3D.new()

## falls192._guard: a full guard standing on its floor (from 0 m) is a candidate
static func note(sb: StaticBody3D, a: Vector2, b: Vector2, y: float, from: float) -> void:
	if ON and from <= 0.01: _todo.append([sb, a, b, y])

## falls192.build, after its guards: the walk runs once the level's colliders are in the physics space
static func start(L: Node3D) -> void:
	if not ON or _todo.is_empty(): return
	var nd: Node = (load("res://scripts/level/swing503/swing503.gd") as GDScript).new(); nd.name = "Swing503"; nd.set("L", L); L.add_child(nd)

func _ready() -> void: _go.call_deferred()

func _go() -> void:
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var ss := L.get_world_3d().direct_space_state
	_q.collision_mask = 1
	var todo := _todo.duplicate(); _todo.clear()
	var curbs := 0
	for t in todo:
		if preload("res://scripts/level/f1159/f1159.gd").gone(t[0]): continue      # (a guard of a level that went before it was looked at)
		var sb: StaticBody3D = t[0]
		if not is_instance_valid(sb): continue
		var a: Vector2 = t[1]; var b: Vector2 = t[2]; var y: float = t[3]
		var along := Vector3(b.x - a.x, 0, b.y - a.y)
		var len := along.length(); along /= len
		var side := Vector3.UP.cross(along)
		# the outward side is the one without floor (as late197: deck inside, nothing under 4 m outside)
		var mid := Vector3((a.x + b.x) * 0.5, y, (a.y + b.y) * 0.5)
		var nrm := Vector3.ZERO
		if _floor(ss, mid - side * 0.6, y) and not _floor(ss, mid + side * 0.6, y): nrm = side
		elif _floor(ss, mid + side * 0.6, y) and not _floor(ss, mid - side * 0.6, y): nrm = -side
		if nrm == Vector3.ZERO:
			if log_on: print("[swing503] guard %s..%s: no outward side found, left as it is" % [a, b])
			continue
		var n := int(ceil(len / L197.STEP))
		var marks: Array = []
		for k in n: marks.append(L197.hook_edge(L, Vector3(a.x, y, a.y) + along * minf((k + 0.5) * L197.STEP, len), nrm, REACH, OUT))
		# runs of curb samples at least MIN_SEG long become curbs; everything else stays guarded
		var runs: Array = []   # [u0, u1, curb]
		var k0 := 0
		for k in range(1, n + 1):
			if k == n or marks[k] != marks[k0]:
				var c: bool = marks[k0] and (k - k0) * L197.STEP >= L197.MIN_SEG
				var u0 := k0 * L197.STEP; var u1 := minf(k * L197.STEP, len)
				if not runs.is_empty() and runs[-1][2] == c: runs[-1][1] = u1
				else: runs.append([u0, u1, c])
				k0 = k
		if not runs.any(func(r): return r[2]): continue
		var h: float = ((sb.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.y
		for r in runs:
			var hh: float = L197.CURB if r[2] else h
			var g := StaticBody3D.new(); g.name = "Falls192Guard"; g.collision_layer = sb.collision_layer; g.collision_mask = 0
			if r[2]: g.set_meta("swing503_curb", true)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
			var l: float = r[1] - r[0]
			bx.size = Vector3(l, hh, 0.3) if absf(along.x) > 0.5 else Vector3(0.3, hh, l)
			cs.shape = bx; g.add_child(cs); L.add_child(g)
			var c0: Vector3 = Vector3(a.x, y, a.y) + along * ((float(r[0]) + float(r[1])) * 0.5)
			g.global_position = c0 + Vector3(0, hh * 0.5, 0)
			if r[2]: curbs += 1
			if log_on: print("[swing503] %s %s -> %s (%.1f m, %.1f m tall, outward %s)" % ["curb" if r[2] else "guard", (Vector3(a.x, y, a.y) + along * r[0]).snapped(Vector3.ONE * 0.1), (Vector3(a.x, y, a.y) + along * r[1]).snapped(Vector3.ONE * 0.1), l, hh, nrm.snapped(Vector3.ONE * 0.01)])
		sb.queue_free()
	print("[swing503] falls192 guards with a hook out past them: %d curb stretch(es)" % curbs)

func _floor(ss: PhysicsDirectSpaceState3D, at: Vector3, y: float) -> bool:
	_q.from = Vector3(at.x, y + 0.6, at.z); _q.to = Vector3(at.x, y - L197.DROP, at.z)
	var hit := ss.intersect_ray(_q)
	return not hit.is_empty() and (hit.normal as Vector3).y > 0.6
