extends RefCounted
## o637 (`--no-o637` = off): what Vesk's own scripts cost a tick (player.gd, his leg / arm layers, the follow camera's wall checks), cut
## without changing his pose, his shots or the camera. No single part is dear; the same small work was done several times over:
##   CAST   cam495: every wall check handed the engine the whole skip list and a new ball size, up to 25 times a frame. Each ball size
##          keeps its own query, and the list is handed over only when it changed (phys498 did this for camera_rig's own casts).
##   LEGS   move495 _solve: each bone was read back from the skeleton after every write; one read per leg and the rest is worked out.
##          _stride: where a clip's stance starts and ends is a constant of the clip, kept.
##   ARMS   move496: one query for the hand and wall rays; "where would the shot leave from" only asked when a layer moved the gun arm.
##          player._pose_gun_arm: the same turns as quaternions.
##   GUN    player._update_weapon: hand, body and rest read once; weapons are shown / hidden only on a change.
##   JETS   player._update_jets: each flame's transform is set once, lights and sparks only when they change.
##   RAIL   player._try_rail: no rail in reach of him = none in reach half a tick back either (phys498's list is good for 2 m).
##   AIM    aim297: its rays keep their query objects.
##   TURN   the torso layers' _turn (vesk_anim, anim55, vesk130): the axis goes into the bone's frame in one step.
## and helpers that can do nothing right now are not called (a call on a cold cache costs 2-3 us before it does any work, ~100 a tick):
##   REACH  player._reach637: rails, hooks, checkpoints and bounce pads are gone through only while one is within 2 m more than its reach;
##          asked again after 2 m or a quarter second. Wall, step and air helpers only on a wall, a lost floor or in the air.
##   CALM   camera_rig._gates: the swing camera's steps rest from half a second after a swing (the framing they would have noted is handed
##          over when the next one starts); the boss-arena ones rest away from the Crane Bot's yard; the rail ones off a rail.
##   IDLE   player._combat: with the blaster down and nothing pressed the aim point is worked out once a drawn frame, not every tick.
## `--o637-check` works out the old answer beside the new one on the same tick, bone by bone, and prints
## "[o637-check] N checks, M over the limit, worst ... mm ... deg" (limits 1 mm / 0.5 deg) when the game ends and every 20 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o637")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o637-check")
const MM := 0.001
const DEG := 0.5
static var _rows := {}             # part -> [checks, over the limit, worst m, worst deg]
static var _next := 0

## `m` metres and `deg` degrees between the old and the new answer
static func note(part: String, m: float, deg := 0.0) -> void:
	if _rows.is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(report)
	var r: Array = _rows.get(part, [0, 0, 0.0, 0.0])
	r[0] += 1
	if m > MM or deg > DEG or is_nan(m) or is_nan(deg):
		r[1] += 1
		if r[1] <= 3: print("[o637-check] DIFFERS %s %.3f mm %.3f deg" % [part, m * 1000.0, deg])
	r[2] = maxf(r[2], m); r[3] = maxf(r[3], deg)
	_rows[part] = r
	var now := Time.get_ticks_msec()
	if now > _next: _next = now + 20000; report()

static func report() -> void:
	var n := 0; var d := 0; var s := ""
	for k in _rows:
		var r: Array = _rows[k]
		n += r[0]; d += r[1]; s += "  %s %d/%d %.4f mm %.4f deg" % [k, r[1], r[0], r[2] * 1000.0, r[3]]
	print("[o637-check] %d checks, %d over the limit |%s" % [n, d, s])

## the drawn joints that matter for a layer: where they are and how they are turned, world space
static func joints(skel: Skeleton3D, ids: Array) -> Array:
	var xf := skel.global_transform
	return ids.map(func(b): return xf * skel.get_bone_global_pose(b))

static func compare(part: String, a: Array, b: Array) -> void:
	var m := 0.0; var deg := 0.0
	for i in a.size():
		var x: Transform3D = a[i]; var y: Transform3D = b[i]
		m = maxf(m, x.origin.distance_to(y.origin))
		deg = maxf(deg, rad_to_deg(x.basis.get_rotation_quaternion().angle_to(y.basis.get_rotation_quaternion())))
	note(part, m, deg)

static func locals(skel: Skeleton3D, ids: Array) -> Array:
	return ids.map(func(b): return skel.get_bone_pose_rotation(b))

static func put(skel: Skeleton3D, ids: Array, q: Array) -> void:
	for i in ids.size(): skel.set_bone_pose_rotation(ids[i], q[i])
