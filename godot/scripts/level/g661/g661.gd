extends "res://scripts/level/g661/fresh.gd"
## g661: birds, cargo drones, vent fans and working turbines leave no trail under TAA on the PC. `--no-g661` = off (and g706 with it),
## `--g661-log` prints what was treated. How: fresh.gd. Numbers: manager/g711/report.md.
const SPIN := 3.0                # rad/s: a spinner slower than this is no fast thing
const START := [12.0, 45.0]      # seconds into the level: when it looks for movers (some are built late)
const SLICE_US := 1000           # of looking, a frame
const REACH := 120.0             # m: how far off fans and drones are treated
const LOOK := 15                 # frames in which every mover is asked once if it is in view
const SLOW := {birds = 0.0, drone = 0.05, fan = 0.05, turbine = FAST}      # rad/s across the view, see Piece.fast (birds beat their wings in their shader: always)

static func wanted() -> bool:
	if _args.has("--no-g661"): return false
	return _args.has("--g661-force") or can()

var movers := []                 # Piece
var found := {}                  # kind -> pieces
var looks := 0                   # times the level was gone through
var _had := {}                   # instance ids
var _in := {}                    # number of a mover in view -> it
var _view := []                  # the same as a list
var _stack: Array[int] = []
var _t := 0.0

func _init() -> void: tag = "g661"

func gather(cam: Camera3D) -> Array:
	_t += get_process_delta_time()
	if looks < START.size() and _t >= START[looks]: _find()
	var eye := cam.get_camera_transform().origin; var to := -cam.get_camera_transform().basis.z
	for i in range(_n % LOOK, movers.size(), LOOK):
		var p: Piece = movers[i]
		var yes := in_view(p, eye, to)
		if yes == _in.has(i): continue
		if yes: _in[i] = p
		else: _in.erase(i)
		_view = _in.values()
	return _view

## generous: all round the picture, so that a quick turn of the camera finds them ready
static func in_view(p: Piece, eye: Vector3, to: Vector3) -> bool:
	if not is_instance_valid(p.g) or not p.g.is_visible_in_tree(): return false
	var d := p.g.global_transform * p.mid - eye; var l := d.length()
	return l < p.r + 5.0 or ((p.kind in ["birds", "turbine"] or l < REACH) and d.dot(to) > 0.25 * l - p.r)

func _find() -> void:
	if _stack.is_empty():
		_stack = [get_parent().get_instance_id()]
		for tb: Dictionary in get_parent().get("turbines"): _add(tb.rotor, "turbine")
	var t0 := Time.get_ticks_usec()
	while not _stack.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US:
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null: continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		_look_at(n)
	if _stack.is_empty():
		looks += 1
		if _args.has("--g661-log"): print("[g661] at %.0f s: %s" % [_t, found])

func _add(n: Node, kind: String) -> void:
	for p: Piece in pieces(n, kind):
		if _had.has(p.g.get_instance_id()): continue
		_had[p.g.get_instance_id()] = true; p.fast = SLOW[kind]; movers.append(p); found[kind] = int(found.get(kind, 0)) + 1

func _look_at(n: Node) -> void:
	if n.get_script():
		var sp = n.get("spinners"); var fl = n.get("flocks")
		if sp is Array:
			for e in sp:
				var node: Node3D = e[0] if e is Array else e.get("node", e.get("n")); var v: float = absf(e[1] if e is Array else e.get("speed", e.get("sp", 0.0)))
				if v < SPIN or not is_instance_valid(node): continue
				_add(node.get_parent() if v >= 20.0 else node, "drone" if v >= 20.0 else "fan")      # (a cargo drone flies as well: all of it)
		if fl is Array:
			for f in fl:
				if f is Dictionary and f.get("node") is Node3D: _add(f.node, "birds")
	if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader:      # (gulls and the loose birds: air150, air499)
		var code: String = n.material_override.shader.code
		if code.contains("TIME") and (code.contains("* side") or code.contains("float beat")): _add(n, "birds")
	if String(n.name).begins_with("fan"):  _add(n, "fan")      # (kit.gd turns these)
