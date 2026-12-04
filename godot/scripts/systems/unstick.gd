extends Node
## Unstick safety net: no fight can stall on a bot stuck out of sight. (`--no-unstick` turns this off, along
## with the ground bots' own wall slide in enemy.gd wall_steer().) A few times a second it looks at the live
## bots near Vesk:
##   Stuck     a ground bot (roller, Work Crew roller, Scrap Hoarder) that hasn't got anywhere for STUCK_T
##             seconds while Vesk can't see it and it has no line to him either (wedged behind a container,
##             grinding a wall, landed in a gap) is moved to an open spot near Vesk that is off his screen,
##             with floor under it, room round it and a clear run at him, and comes on from there. Never
##             while anyone could see it go: it must be unseen where it is and where it lands. Not mid-attack.
##   Hidden    the last one or two bots of a story fight that Vesk hasn't seen for CALL_T seconds: Dodger
##             points them out (a short subtitled line, he zips that way, lime ping brackets on the bot and a soft
##             ping from where it is; the HUD's off-screen chevrons already point at bots off the screen), again
##             every CALL_GAP while it lasts. Vesk wandered out of the fight zone (the bots keep to it) with every
##             bot out of sight that long: the same, whatever is left ("The fight's back this way!").
##             Voiced (audio/voice/us_one|two|back_<n>, art/voice_callouts13.py); without the file (or with
##             `--no-new-voice4`) the line shows as a subtitle only.
## `--unstick-log` (or the enemy test) prints each move and call.

const STEP := 0.25
const STUCK_T := 6.0         # not getting anywhere, unseen and with no line to Vesk this long: moved
const MOVE_D := 1.5          # moving this far from where it was counts as getting somewhere
const CALL_T := 12.0         # the last bots of a fight hidden this long: Dodger points them out
const CALL_GAP := 18.0
## where to look for a landing spot, in twelfths of a turn from behind the camera: off to Vesk's sides first
## (it rolls in from the edge of the screen), straight behind the camera and ahead of him last
const SIDES := [3, -3, 2, -2, 4, -4, 1, -1, 5, -5, 0, 6]
const LINES_ONE := ["One left! It's hiding over there!", "Last one! It's round the back, follow me!", "There's one more! Over here!"]
const LINES_BACK := ["Hey! The fight's back this way!", "Wrong way, big guy! Grudd's bots are back here!"]
const LINES_TWO := ["Two left! One's skulking over there!", "Couple more! One's hiding this way!"]

static var _args := OS.get_cmdline_user_args()
var off := _args.has("--no-unstick")
var log_on := _args.has("--unstick-log")
var acc := 0.0
var track := {}              # bot instance id -> { anchor, t, hid, cd }
var call_cd := 0.0
var moves := 0
var calls := 0
var _ball := SphereShape3D.new()

func _ready() -> void:
	if off:
		set_physics_process(false); return
	_ball.radius = 0.62

func _physics_process(dt: float) -> void:
	acc += dt
	call_cd -= dt
	if acc < STEP: return
	var step := acc; acc = 0.0
	var pl: Node3D = Game.player
	if pl == null or Game.input_locked: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var pp := pl.global_position
	var live := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if b.dead or not (b is CharacterBody3D) or not b.is_inside_tree(): continue
		var bp: Vector3 = b.global_position
		var id: int = b.get_instance_id()
		live[id] = true
		var e: Dictionary = track.get(id, {})
		if e.is_empty():
			e = { anchor = bp, t = 0.0, hid = 0.0, cd = 0.0 }; track[id] = e
		var seen := _seen(cam, b, pl)
		e.hid = 0.0 if seen else e.hid + step
		e.cd = maxf(0.0, e.cd - step)
		if not _ground(b): continue
		var flat := Vector2(bp.x - e.anchor.x, bp.z - e.anchor.z)
		if flat.length() > MOVE_D or absf(bp.y - e.anchor.y) > 1.5:
			e.anchor = bp; e.t = 0.0
		elif not seen and Vector2(bp.x - pp.x, bp.z - pp.z).length() > 3.0 and not _line(b, pl):
			e.t += step
		else:
			e.t = maxf(0.0, e.t - step * 2.0)
		if e.t >= STUCK_T and e.cd <= 0.0 and b.can_relocate():
			e.cd = 3.0
			if _relocate(b, pl, cam):
				e.anchor = b.global_position; e.t = 0.0; e.hid = 0.0; e.cd = 8.0
	for id in track.keys(): if not live.has(id): track.erase(id)
	_call_out(pl)

## A ground bot the safety net may move (fliers go round things; the Crew Chief has his own pylon deck).
func _ground(b: Node) -> bool:
	return (b as CharacterBody3D).collision_mask & 1 != 0 and b.get("flier") != true and b.kind() != "chief" and b.has_method("can_relocate")

## On Vesk's screen with nothing solid between the camera and it.
func _seen(cam: Camera3D, b: Node3D, pl: Node3D) -> bool:
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position
	return _on_screen(cam, c, 20.0) and _clear(cam.global_position, c, [pl.get_rid(), b.get_rid()])

func _on_screen(cam: Camera3D, p: Vector3, margin: float) -> bool:
	if cam.is_position_behind(p): return false
	return get_viewport().get_visible_rect().grow(margin).has_point(cam.unproject_position(p))

func _clear(a: Vector3, b: Vector3, ex: Array) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = ex
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## The bot has a line on Vesk (it could reach or shoot him from where it is): over a barricade counts.
func _line(b: Node3D, pl: Node3D) -> bool:
	var hc := pl.global_position + Vector3(0, 1.0, 0)
	var ex := [pl.get_rid(), b.get_rid()]
	return _clear(b.global_position + Vector3(0, 0.6, 0), hc, ex) or _clear(b.global_position + Vector3(0, 1.8, 0), hc, ex)

## Move `b` to an open spot 5-12 m from Vesk that is off his screen, on the floor he stands on, inside the
## bot's zone, with room round it and a clear, floored run at him. False if there is none right now.
func _relocate(b: CharacterBody3D, pl: Node3D, cam: Camera3D) -> bool:
	var space := get_viewport().get_world_3d().direct_space_state
	var pp := pl.global_position
	var fy := _floor_y(space, pp + Vector3(0, 0.5, 0), 4.0)
	if fy == INF: return false      # Vesk is in the air or over a gap: try again in a moment
	var zone: Rect2 = b.get("zone") if b.get("zone") is Rect2 else Rect2()
	var back := pp - cam.global_position; back.y = 0
	var a0 := atan2(-back.z, -back.x) if back.length() > 0.1 else randf() * TAU     # behind the camera
	var ex := [pl.get_rid(), b.get_rid()]
	for r in [8.0, 6.0, 10.5, 12.5]:
		for o in SIDES:
			var a: float = a0 + float(o) * TAU / 12.0 + randf_range(-0.15, 0.15)
			var q := Vector3(pp.x + cos(a) * r, fy, pp.z + sin(a) * r)
			if zone.size.x > 0.0 and not zone.grow(-1.0).has_point(Vector2(q.x, q.z)): continue
			var gy := _floor_y(space, q + Vector3(0, 2.2, 0), 4.2)
			if gy == INF or absf(gy - fy) > 0.6: continue
			q.y = gy
			var mid := (q + Vector3(pp.x, fy, pp.z)) * 0.5
			if absf(_floor_y(space, mid + Vector3(0, 2.2, 0), 4.2) - fy) > 0.8: continue     # no gap on the way
			if not _clear(q + Vector3(0, 0.6, 0), Vector3(pp.x, fy + 0.6, pp.z), ex): continue
			var top := q + Vector3(0, 1.3, 0)
			if _on_screen(cam, q + Vector3(0, 0.6, 0), 60.0) or _on_screen(cam, top, 60.0):
				if _clear(cam.global_position, q + Vector3(0, 0.6, 0), ex) or _clear(cam.global_position, top, ex): continue
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = _ball
			sq.transform = Transform3D(Basis(), q + Vector3(0, 0.8, 0)); sq.collision_mask = 1 | 4; sq.exclude = ex
			if not space.intersect_shape(sq, 1).is_empty(): continue
			var from := b.global_position
			b.global_position = q + Vector3(0, 0.05, 0)
			b.velocity = Vector3.ZERO
			b.set("wall_t", 0.0); b.set("slide_t", 0.0); b.set("slide_n", 0)
			moves += 1
			if log_on or Engine.has_meta("et_log"):
				print("[unstick] moved %s from %s to %s (%.1f m from vesk)" % [b.kind(), from.snapped(Vector3(0.1, 0.1, 0.1)), q.snapped(Vector3(0.1, 0.1, 0.1)), r])
			return true
	return false

## Height of the walkable floor under `from` (within `depth`), or INF.
func _floor_y(space: PhysicsDirectSpaceState3D, from: Vector3, depth: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, depth, 0)); q.collision_mask = 1
	var h := space.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.8: return INF
	return h.position.y

## The last bots of a story fight, hidden a while: Dodger points one out.
func _call_out(pl: Node3D) -> void:
	var st: Node = Game.story
	if st == null or not st.get("active") or call_cd > 0.0: return
	var z: Dictionary = st.zones[st.index] if st.index >= 0 and st.index < st.zones.size() else {}
	if z.is_empty() or z.get("kind", "") != "": return
	var left: Array = []
	for b in st.alive:
		if not is_instance_valid(b) or b.dead: continue
		if b.get("members") is Array:
			for m in b.members: if is_instance_valid(m) and not m.dead: left.append(m)
		else: left.append(b)
	# Vesk has wandered out of the fight (the bots keep to their zone): any number left counts
	var pp := pl.global_position
	var outside := not (z.rect as Rect2).grow(2.0).has_point(Vector2(pp.x, pp.z))
	# (also mid-fight: a breather wave or a small one waits for the last bots of the one before)
	if left.is_empty() or (not outside and left.size() > 2): return
	var pick: Node3D = null
	var pd := INF
	for b in left:
		var e: Dictionary = track.get(b.get_instance_id(), {})
		if e.is_empty() or e.hid < CALL_T: return      # one of them has been in sight lately: no call
		var d: float = (b.global_position - pl.global_position).length()
		if d < pd: pd = d; pick = b
	if pick == null: return
	if Snd.voice_player and Snd.voice_player.playing: call_cd = 1.0; return
	call_cd = CALL_GAP
	calls += 1
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var ping: Node = Game.main.get_node_or_null("DodgerPing") if Game.main else null
	var c: Vector3 = pick.center() if pick.has_method("center") else pick.global_position
	if dg and dg.get("state") == "follow":
		var lines: Array = LINES_BACK if outside else LINES_ONE if left.size() == 1 else LINES_TWO
		var li := randi() % lines.size()
		var vid := "us_%s_%d" % ["back" if outside else "one" if left.size() == 1 else "two", li + 1]
		if Snd.has_voice(vid): Snd.voice(vid)
		else: Snd.line_started.emit("dodger_call_hidden", "dodger", lines[li])
		dg.call("ping_zip", c + Vector3(0, 1.5, 0), 1.4)
	if ping and ping.get("marks") is Array and not ping.get("off"):
		(ping.marks as Array).append({ node = pick, t = 7.0, stun = 0.0, born = 0.0 })
		Snd.at("dodger_ping", c, -8, 0.05)     # a soft ping from where it is hiding (which way to turn, by ear)
	if log_on or Engine.has_meta("et_log"):
		print("[unstick] dodger points out a hidden %s, %.1f m away (%d left%s)" % [pick.kind(), pd, left.size(), ", vesk outside the zone" if outside else ""])
