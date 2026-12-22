extends Node
## perf504 (2026-12-22): smoke, steam and spark emitters rest while nobody can see them. `--no-perf504` = off. PC only.
## Godot steps every CPUParticles3D on the main thread and uploads it to the graphics card whether or not it is drawn (GPU emitters
## are already skipped by the renderer when they are out of view). About 75 of them loop in level 1; most are behind the
## camera or past the distance where they stop being drawn.
##   Rest   a looping emitter that stands still and has run for a full lifetime (so its plume is in its steady state) stops being
##          stepped while it is off screen or past its draw distance. It keeps its puffs and carries on from there: a plume
##          looks the same whichever moment of its loop you see.
##   Wake   the frame its box touches the view (VisibleOnScreenNotifier3D: the renderer's own culling, with a box that holds every
##          puff it can throw), when it comes within SLACK m of its draw distance, or when its owner switches it off, restarts
##          it or moves it (one that moves is left alone for good).
## Never touched: one-shots, bursts, emitters carried by something, hidden ones.
## `--perf504-log` prints what rests; `--perf504-check` compares every box with the puffs really in the air, and counts
## frames in which a resting emitter's puffs were in view (needs a renderer: xvfb). `--perf504-spin`: a camera of its own at Vesk's
## head that turns 150 degrees a second; `--perf504-control` shrinks the boxes, so the check must then find some.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-perf504")
const SLACK := 14.0           # m past the draw distance before it rests (a full round of looks takes ROUND frames)
const ROUND := 20
const JUMP := 6.0             # m in one frame: a cut or teleport, look at all of them at once

class E:
	var n: CPUParticles3D
	var v: VisibleOnScreenNotifier3D
	var at := Vector3.ZERO
	var r := 0.0
	var since := -1.0         # game time its unbroken emitting began
	var rest := false
	var seen := true          # its box is in view
	var past := false

var list: Array[E] = []
var stack: Array = []
var fresh: Array = []         # emitters added after the walk: [instance id, game time to look]
var t := 0.0
var _i := 0
var _cam := Vector3.INF
var _screen := DisplayServer.get_name() != "headless"      # (nothing is culled in a headless run: only the distance rule)
var _args := OS.get_cmdline_user_args()
var log_on := _args.has("--perf504-log")
var check := _args.has("--perf504-check")
var _bad := 0
var _boxes := 0
var _log_t := 0.0
var _spin: Camera3D = null
var _late := {}               # (check) instance id -> frames in a row it rested in view
var _longest := 0
var _bare_n := -1

static func wanted() -> bool: return ON and not Device.phone()

func _ready() -> void:
	process_priority = 900            # after the camera has moved
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().node_added.connect(func(n: Node): if n is CPUParticles3D and t > 0.0: fresh.append([n.get_instance_id(), t + 1.0]))

func _process(dt: float) -> void:
	t += dt
	if _args.has("--perf504-spin"): _bare()
	if t < 15.0: return               # the level builds and its look passes run first
	if stack.is_empty() and _cam == Vector3.INF: stack = [Game.level] if Game.level else []; _cam = Vector3.ZERO; fresh.clear()
	for k in mini(400, stack.size()):      # one walk, a slice a frame
		if stack.is_empty(): break
		var n = stack.pop_back()
		if not is_instance_valid(n): continue
		stack.append_array(n.get_children())
		if n is CPUParticles3D: _take(n)
	if not fresh.is_empty() and stack.is_empty() and t >= float(fresh[0][1]):
		var n := instance_from_id(int(fresh.pop_front()[0])) as CPUParticles3D
		if n and n.is_inside_tree() and Game.level and Game.level.is_ancestor_of(n): _take(n)
	var cam := get_viewport().get_camera_3d()
	if cam == null or list.is_empty(): return
	var c := cam.global_position
	var all := c.distance_to(_cam) > JUMP
	_cam = c
	for k in (list.size() if all else ceili(list.size() / float(ROUND))):
		if list.is_empty(): break
		_i = (_i + 1) % list.size()
		if not _look(list[_i], c): _drop(_i)
	if log_on or check: _report(dt, cam)

func _take(n: CPUParticles3D) -> void:
	if n.one_shot or n.explosiveness > 0.9: return
	for e in list: if e.n == n: return
	var e := E.new()
	e.n = n; e.at = n.global_position; e.r = reach(n) * (0.05 if _args.has("--perf504-control") else 1.0)
	if _screen:
		e.v = VisibleOnScreenNotifier3D.new()
		e.v.aabb = AABB(-Vector3.ONE * e.r, Vector3.ONE * e.r * 2.0)
		e.v.position = e.at
		e.v.screen_entered.connect(func(): e.seen = true; if e.rest and not e.past: _wake(e))
		e.v.screen_exited.connect(func(): e.seen = false)
		add_child(e.v)
	list.append(e)

## false = let go of it
func _look(e: E, c: Vector3) -> bool:
	var n := e.n
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	if n.global_position.distance_squared_to(e.at) > 0.0004: _wake(e); return false     # carried by something
	if e.rest and n.is_processing_internal(): e.rest = false; e.since = t               # its owner restarted it
	if not n.emitting or not n.is_visible_in_tree(): _wake(e); e.since = -1.0; return true
	if e.since < 0.0: e.since = t
	var end := n.visibility_range_end
	e.past = end > 0.0 and c.distance_to(e.at) > end + n.visibility_range_end_margin + SLACK
	var hide := e.past or not e.seen
	if hide and not e.rest and t - e.since > n.lifetime / maxf(0.05, n.speed_scale) + n.preprocess + 0.5:
		e.rest = true; n.set_process_internal(false)
	elif not hide: _wake(e)
	return true

func _wake(e: E) -> void:
	if not e.rest: return
	e.rest = false
	if is_instance_valid(e.n): e.n.set_process_internal(true)

func _drop(i: int) -> void:
	var e := list[i]
	if e.v and is_instance_valid(e.v): e.v.queue_free()
	list.remove_at(i)

static func _top(c: Curve) -> float: return maxf(1.0, c.max_value) if c else 1.0

## how far from the emitter a puff can get, its own size included (m, generous)
static func reach(n: CPUParticles3D) -> float:
	var ext := 0.0
	match n.emission_shape:
		CPUParticles3D.EMISSION_SHAPE_SPHERE, CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE: ext = n.emission_sphere_radius
		CPUParticles3D.EMISSION_SHAPE_BOX: ext = n.emission_box_extents.length()
		CPUParticles3D.EMISSION_SHAPE_POINTS, CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS:
			for p in n.emission_points: ext = maxf(ext, p.length())
		CPUParticles3D.EMISSION_SHAPE_RING: ext = n.emission_ring_radius + n.emission_ring_height
	var l := n.lifetime
	var v: float = n.initial_velocity_max * _top(n.linear_accel_curve) + absf(n.initial_velocity_min)
	var a := n.gravity.length() * 1.4        # (smoke383's gusts swing it)
	a += maxf(absf(n.linear_accel_max), absf(n.linear_accel_min)) * _top(n.linear_accel_curve)
	a += maxf(absf(n.radial_accel_max), absf(n.radial_accel_min)) * _top(n.radial_accel_curve)
	a += maxf(absf(n.tangential_accel_max), absf(n.tangential_accel_min)) * _top(n.tangential_accel_curve)
	var sz := 0.0
	if n.mesh: sz = n.mesh.get_aabb().size.length() * 0.5 * n.scale_amount_max * _top(n.scale_amount_curve)
	var sc := n.global_basis.get_scale()
	return (ext + v * l + 0.5 * a * l * l + sz) * maxf(1.0, maxf(sc.x, maxf(sc.y, sc.z))) * 1.1 + 0.5

## (spin check) software rendering can't draw the level in good time: nothing is drawn until 14 s, then only the particles are
func _bare() -> void:
	get_viewport().disable_3d = t < 14.0
	if t < 14.0 or int(t * 2.0) == _bare_n: return
	_bare_n = int(t * 2.0)
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is CPUParticles3D): (g as GeometryInstance3D).layers = 0
	for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false

func _report(dt: float, cam: Camera3D) -> void:
	_log_t += dt
	if check:
		if _args.has("--perf504-spin"):
			if _spin == null: _spin = Camera3D.new(); _spin.fov = 75.0; _spin.far = cam.far; add_child(_spin); _spin.current = true
			_spin.global_position = (Game.player as Node3D).global_position + Vector3(0, 1.8, 0)
			_spin.rotation = Vector3(sin(t * 0.7) * 0.4, t * deg_to_rad(150.0), 0)
			_spin.reset_physics_interpolation()
		for e in list:
			if not is_instance_valid(e.n): continue
			if not e.rest or e.past: _late.erase(e.n.get_instance_id()); continue
			var ab := e.n.global_transform * e.n.capture_aabb()
			var vis := cam.is_position_in_frustum(ab.get_center())
			for i in 8: vis = vis or cam.is_position_in_frustum(ab.get_endpoint(i))
			var id := e.n.get_instance_id()
			_late[id] = int(_late.get(id, 0)) + 1 if vis else 0
			if vis: _bad += 1; _longest = maxi(_longest, int(_late[id]))
	if _log_t < 2.0: return
	_log_t = 0.0
	var rest := 0; var past := 0; var worst := 0.0; var who := ""
	for e in list:
		if not is_instance_valid(e.n): continue
		if e.rest: rest += 1; past += int(e.past)
		elif check and e.n.emitting:
			var ab := e.n.global_transform * e.n.capture_aabb()
			_boxes += 1
			var k := maxf((ab.position - e.at).length(), (ab.end - e.at).length()) / e.r
			if ab.size.length() > 0.0 and k > worst: worst = k; who = String(e.n.get_path()).right(60)
	print("[perf504] t %.0f: %d emitters, %d rest (%d of them past their draw distance), frames a resting one was in view %d (%d in a row at most)%s" % [t, list.size(), rest, past, _bad, _longest, ", fullest box %.2f %s (%d boxes)" % [worst, who, _boxes] if check else ""])
