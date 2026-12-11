extends Node
## way96: dev tool `--wayfind-spot=<goal_id>` (e.g. `plaza`; any story zone id). Starts a normal new game, then marks every zone
## before <goal_id> as done (their effects applied quietly, like Continue) so the story's current goal IS that zone, with the
## wayfinding beacon and way-in exactly as the player sees them, and stands Vesk `--way96-back=<m>` (default 7) behind the way-in point
## (the first VIA point if the zone has one, else the zone centre), facing it. Use with the ordinary `--shot=<png> --frames=<n>`
## (the follow camera frames it) and `--no-cutscenes`; `--way96-view=side|high|far` swaps in a fixed camera instead.
## `--way96-skip-gates` is not needed: earlier zones' open_gates are applied. Prints `[way96] ...` lines. `--no-way96` disables the tool
## and the beacon tweak (way96_beacon.gd). Not part of normal play: it only exists when `--wayfind-spot=` is on the command line.
const Way := preload("res://scripts/systems/wayfinding.gd")
var id := ""
var back := 7.0
var view := ""
var _cam: Camera3D
var _eye := Vector3.ZERO
var _look := Vector3.ZERO

static func wanted() -> String:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-way96"): return ""
	var spot := ""
	for a in args:
		if a.begins_with("--wayfind-shot="): return ""
		if a.begins_with("--wayfind-spot="): spot = a.substr(15)
	return spot

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way96-back="): back = float(a.substr(13))
		elif a.begins_with("--way96-view="): view = a.substr(13)
	_run.call_deferred()

func _run() -> void:
	for i in 20000:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if Game.story != null and "zones" in Game.story and not Game.story.zones.is_empty() and Game.player != null and Game.cam != null: break
	var st = Game.story
	var idx := -1
	for i in st.zones.size(): if st.zones[i].id == id: idx = i
	if idx < 0:
		var ids := []
		for z in st.zones: ids.append(z.id)
		push_error("[way96] unknown goal id '%s'; zones: %s" % [id, ids]); print("[way96] unknown goal id ", id, " zones: ", ids)
		return
	# a few frames for the story's own start (its first _advance) to settle, then take over
	for i in 6:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for k in idx:
		var z: Dictionary = st.zones[k]
		(Game.data.completed as Dictionary)["%s:%s" % [Game.data.level, z.id]] = true
		st._apply_effects(z, true)
	st.index = idx; st.active = false; st.wave = 0
	var goal := Vector3.ZERO
	var wf: Node = Game.main.get_node_or_null("Wayfinding")
	var z2: Dictionary = st.zones[idx]
	var c: Vector2 = z2.rect.get_center()
	goal = Vector3(c.x, float(z2.get("y", 0.0)), c.y)
	var vias: Array = Way.VIA.get(id, [])
	var from: Vector3 = Game.level.start_pos
	var target: Vector3 = vias[0] if not vias.is_empty() else goal
	var dir := Vector3(target.x - from.x, 0, target.z - from.z)
	# facing: from the way-in toward the goal when it has one, else from the previous zone's centre
	if idx > 0:
		var pc: Vector2 = st.zones[idx - 1].rect.get_center()
		dir = Vector3(target.x - pc.x, 0, target.z - pc.y)
	if not vias.is_empty() and (vias.size() > 1 or true):
		var nxt: Vector3 = vias[1] if vias.size() > 1 else goal
		var d2 := Vector3(nxt.x - target.x, 0, nxt.z - target.z)
		if d2.length() > 1.0: dir = d2
	dir = dir.normalized()
	var p := target - dir * back
	var space: PhysicsDirectSpaceState3D = Game.level.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 12, 0), 1)
	var h := space.intersect_ray(q)
	p.y = (h.position.y + 0.1) if not h.is_empty() else target.y + 0.1
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO
	pl.respawn_pos = p
	var yaw := atan2(dir.x, dir.z)
	pl.face_yaw = yaw
	Game.cam.yaw = yaw
	if Game.cam.has_method("snap"): Game.cam.snap(pl)
	print("[way96] spot %s: Vesk at %s facing yaw %.2f, way-in %s, zone goal %s, story index %d" % [id, p, yaw, target, goal, st.index])
	_eye = p; _look = target
	if view != "":
		_cam = Camera3D.new(); _cam.fov = 60; Game.main.add_child(_cam)
	for i in 400:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var gs: Array = wf.goals() if wf and wf.has_method("goals") else []
		if i == 20 or i == 100: print("[way96] goals %s beacons visible %d" % [gs, _vis(wf)])
		if _cam != null:
			var f := dir; var r := Vector3(-f.z, 0, f.x)
			match view:
				"side": _eye = p + r * 9.0 + Vector3(0, 2.5, 0) + f * back * 0.5
				"high": _eye = p - f * 6.0 + Vector3(0, 9.0, 0)
				_: _eye = p - f * 14.0 + Vector3(0, 6.0, 0)
			_cam.current = true; _cam.global_position = _eye; _cam.look_at(target + Vector3(0, 6.0 if view != "side" else 3.0, 0))

func _vis(wf: Node) -> int:
	var n := 0
	if wf == null: return 0
	for b in wf.beacons: if b.root.visible: n += 1
	return n
