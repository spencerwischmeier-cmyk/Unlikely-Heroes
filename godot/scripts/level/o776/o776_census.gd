extends Node
## o776 census (`--o776-census=<file>`, `--o776-wait=<s>`, default 30): Vesk stands at eight places in turn, the camera behind him, and
## for 120 frames every animation step (AnimationMixer.mixer_updated) and bone pass (Skeleton3D.skeleton_updated) in the
## level is counted. One row per skeleton or player: steps and passes a frame, in the picture or not, hidden or not, its owner. Runs headless.
## With `--o776-ab` it times instead: o776 goes off and on every 51 frames, 20 times at each place, and the mean time of a whole frame is
## printed for both (the first 3 frames of a block are left out). Run it on an idle machine.
const LOG := preload("res://scripts/level/draw309/draw309_log.gd")
const VIEWS := { start = [Vector3(0, 0.5, 91), PI], plaza = [Vector3(0, 0.1, 40), PI], docks = [Vector3(39, 0.1, 24), PI],
	pier_c = [Vector3(64, 6.1, -38), -PI / 2], terrace = [Vector3(-32, 0.1, 40), -PI / 2], gardens = [Vector3(-23, 8.9, -36), PI / 2],
	dish = [Vector3(17, 20.1, -31), -PI * 0.75], yard = [Vector3(0, 0.1, -62), PI] }     # (draw309's places)
const O776 := preload("res://scripts/level/o776/o776.gd")
const FRAMES := 120
const BLOCK := 51
var out := ""
var wait := 30.0
var _t := 0.0
var _at := -1
var _left := 0
var cam: Camera3D
var rows := {}        # node id -> [node path, class, owner, updates, frames in the picture, frames hidden, body, bones]
var f: FileAccess
var ab := OS.get_cmdline_user_args().has("--o776-ab")
var _us := {false: [], true: []}
var _last := 0

static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o776-census="): return a.substr(14)
	return ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 3000
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o776-wait="): wait = float(a.substr(12))
	f = FileAccess.open(arg(), FileAccess.WRITE)
	f.store_line("view\tpath\tclass\towner\tupdates\tseen\thidden\tframes\tdist\tbones")
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 2000.0; add_child(cam)

func _process(dt: float) -> void:
	_t += dt
	if _t < wait: return
	if _at >= 0:
		cam.make_current()
		if _t < wait + 3.0: return                 # (3 s to settle)
		if _left == 0:
			_left = BLOCK * 40 if ab else FRAMES
			_last = Time.get_ticks_usec()
			if not ab: _hook()
			return
		if ab: _time()
		else: _tick()
		_left -= 1
		if _left > 0: return
		if ab: _print_ab()
		else: _write()
	_at += 1; _t = wait
	if _at >= VIEWS.size(): f.close(); print("[o776] CENSUS done"); set_process(false); get_tree().quit(); return
	var v: Array = VIEWS.values()[_at]
	var d := Vector3(sin(v[1]), 0, cos(v[1]))
	if is_instance_valid(Game.player): Game.player.global_position = v[0]; Game.player.set("velocity", Vector3.ZERO)
	cam.look_at_from_position((v[0] as Vector3) - d * 5.5 + Vector3.UP * 2.6, (v[0] as Vector3) + d * 8.0 + Vector3.UP * 1.2)

func _time() -> void:
	var now := Time.get_ticks_usec()
	if _left % BLOCK < BLOCK - 3: _us[O776.ON].append(now - _last)
	if _left % BLOCK == 0: O776.ON = not O776.ON
	_last = Time.get_ticks_usec()

func _print_ab() -> void:
	var s := ""
	for on in [false, true]:
		var a: Array = _us[on]; a.sort(); var n := int(a.size() * 0.95); var sum := 0.0      # (the slowest 5 % are other work)
		for i in n: sum += a[i]
		s += " %s %.3f ms (median %.3f)" % ["on" if on else "off", sum / n / 1000.0, a[a.size() / 2] / 1000.0]
		_us[on] = []
	print("[o776] AB %s%s" % [VIEWS.keys()[_at], s])
	O776.ON = true

func _hook() -> void:
	rows.clear()
	for c in ["AnimationMixer", "Skeleton3D"]:
		for n in get_tree().root.find_children("*", c, true, false):
			var id: int = n.get_instance_id()
			var body: Node = n
			while body and not body is Node3D: body = body.get_parent()
			rows[id] = [str(n.get_path()).trim_prefix("/root/Main/"), n.get_class(), LOG.owner_key(body) if body else "", 0, 0, 0, body, n.get_bone_count() if n is Skeleton3D else 0]
			(n.skeleton_updated if n is Skeleton3D else n.mixer_updated).connect(_up.bind(id))

func _up(id: int) -> void: if _left > 0 and rows.has(id): rows[id][3] += 1

func _tick() -> void:
	for r in rows.values():
		var b = r[6]
		if not is_instance_valid(b) or not b.is_inside_tree(): continue
		if not b.is_visible_in_tree(): r[5] += 1
		elif cam.is_position_in_frustum(b.global_position + Vector3.UP * 0.9): r[4] += 1

func _write() -> void:
	for id in rows:
		var r: Array = rows[id]; var n := instance_from_id(id)
		if n != null: (n.skeleton_updated if n is Skeleton3D else n.mixer_updated).disconnect(_up.bind(id))
		var d: float = r[6].global_position.distance_to(cam.global_position) if is_instance_valid(r[6]) and r[6].is_inside_tree() else -1.0
		f.store_line("%s\t%s\t%s\t%s\t%d\t%d\t%d\t%d\t%.0f\t%d" % [VIEWS.keys()[_at], r[0], r[1], r[2], r[3], r[4], r[5], FRAMES, d, r[7]])
