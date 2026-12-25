extends Node3D
## A MOVIE SET for one cutscene (cine42). Instead of filming the running level as it is, a cutscene dresses its own
## set: only the level art around the spots the scene films stays up (plus a light far backdrop for vistas), and
## everything else is struck for the length of the scene: gameplay pieces (enemies, crowds, traffic, pickups, hint
## signs, beacons, the player), far-off clutter, and every area the scene never visits. The set has its own
## environment (a copy of the level's, for the scene to grade) and its own actors and lights, which live under this
## node. take() puts the level back exactly as it was.
##
## The set uses the level's own pieces where they stand, nothing is copied or moved: no extra memory, no extra shader
## instance-uniform slots (the web/phone renderer has only 4096 for the whole game), and the area "life" scripts
## keep finding and animating their pieces (flags, cranes, smoke keep moving on the set).
##
##   var s := MovieSet.new(); Game.main.add_child(s)
##   s.dress(center, radius)            # keep the art around a spot (once per area the scene visits)
##   s.dress(center, 900.0, 0.02)       # a far backdrop: pieces smaller than 2 % of their distance are struck
##   s.show_set()                       # strike the rest, switch to the set's environment
##   s.take()                           # strike the set: the level comes back as it was
## Debug: --cine-log prints what the set kept and struck.

const CHAR_LAYER := 1 << 19   # render layer 20: cutscene actors (the per-shot light rig lights only this layer)
## script file names of gameplay things that never appear on a set (the node and everything under it)
const SKIP_SCRIPTS := ["enemy", "player", "citizen", "crowd", "pickup", "washer", "bolt", "beacon", "wayfind", "hint",
	"waypoint", "objective", "marker", "tip", "dodger_life", "gizmart", "shop", "kiosk", "panic", "traffic", "gull",
	"bot", "crew", "hornet", "roller", "boss", "crane_finale", "monkey", "unstick", "teach", "drum", "checkpoint"]

var _areas: Array = []  # [center, radius, far_cull]
var _struck: Array = [] # nodes this set hid (they were visible): shown again by take()
var _kept: Array = []   # the set's pieces
var _we: WorldEnvironment
var _we_env: Environment
var env: Environment    # the set's own environment (a copy of the level's; scenes may grade it)
var sun: DirectionalLight3D
var stats := {kept = 0, struck = 0, gameplay = 0, far = 0}
var _log := OS.get_cmdline_user_args().has("--cine-log")

func _init() -> void:
	name = "MovieSet"

## Keep the level art within `radius` of `center`. `far_cull` also strikes pieces smaller than that fraction of their
## distance (keeps wide vistas light).
func dress(center: Vector3, radius: float, far_cull := 0.0) -> void:
	_areas.append([center, radius, far_cull])

## Strike everything that is not on the set and switch the world to the set's environment.
func show_set() -> void:
	var t0 := Time.get_ticks_usec()
	if not _sliced:
		for c in Game.main.get_children(): if _looked_at(c): _walk(c)
	for c in Game.main.get_children():
		if c is WorldEnvironment: _we = c; break
	if _we:
		_we_env = _we.environment
		env = _we_env.duplicate() if _we_env else Environment.new()
		_we.environment = env
		_grade(env)
	var main_sun = Game.main.get("sun")
	if main_sun is DirectionalLight3D: sun = main_sun
	if _log: print("[cine] set up (%d areas): %d pieces kept; struck %d (%d gameplay, %d far clutter) in %.1f ms" % [
		_areas.size(), stats.kept, stats.struck, stats.gameplay, stats.far, (Time.get_ticks_usec() - t0) / 1000.0])

func _looked_at(c: Node) -> bool:
	if c == self or not (c is Node3D) or c is Camera3D or c is DirectionalLight3D: return false
	return c != Game.player   # (the cutscene player hides Vesk himself)

## o1121: the same walk in slices, before show_set(): true once every piece has been looked at. Only while the screen is dark.
var _sliced := false
var _todo: Array = []
func step(us: int) -> bool:
	if not _sliced:
		_sliced = true
		for c in Game.main.get_children(): if _looked_at(c): _todo.append(c)
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty():
		var n = _todo.pop_back()
		if is_instance_valid(n) and (n as Node).is_inside_tree() and _look(n): _todo.append_array((n as Node).get_children())
		if Time.get_ticks_usec() - t0 > us: return _todo.is_empty()
	return true

func _strike(n: Node3D) -> void:
	n.visible = false
	_struck.append(n)
	stats.struck += 1

func _walk(n: Node) -> void:
	if _look(n): for c in n.get_children(): _walk(c)

## strikes or keeps one piece; true = its children are to be looked at as well
func _look(n: Node) -> bool:
	if n is Node3D and not (n as Node3D).visible: return false
	if _gameplay(n):
		stats.gameplay += 1
		_strike(n as Node3D)
		return false
	if n is VisualInstance3D or n is FogVolume:
		if not _on_set(n as Node3D): _strike(n as Node3D); return false
		stats.kept += 1
		_kept.append(n)
	return true

func _gameplay(n: Node) -> bool:
	if not (n is Node3D): return false
	if n is CharacterBody3D or n.has_meta("hint"): return true
	if n.is_in_group("bots") or n.is_in_group("boss") or n.is_in_group("boss_parts"): return true
	if n is MeshInstance3D and (n as MeshInstance3D).skin != null: return true   # skinned: crowd and cast models
	var s: Script = n.get_script()
	if s:
		var p := s.resource_path.get_file().to_lower()
		for k in SKIP_SCRIPTS: if p.contains(k): return true
	return false

func _on_set(n: Node3D) -> bool:
	var ab := AABB(n.global_position, Vector3.ZERO)
	if n is VisualInstance3D: ab = n.global_transform * (n as VisualInstance3D).get_aabb()
	var size := ab.size.length()
	var far := false
	for ar in _areas:
		var d: float = ar[0].clamp(ab.position, ab.end).distance_to(ar[0])
		if d > ar[1]: continue
		if ar[2] > 0.0 and size < d * ar[2]: far = true; continue
		return true
	if far: stats.far += 1
	return false

## Camera cheat for one shot: strike the set pieces that block the line from `a` to `b` (within `r` metres of it,
## between 5 % and 90 % of the way, pieces no bigger than `max_size`, so islands and the target itself stay).
## Returns them for unclear().
func clear_line(a: Vector3, b: Vector3, r := 1.0, max_size := 30.0) -> Array:
	var out: Array = []
	var ab_len := a.distance_to(b)
	if ab_len < 0.1: return out
	for n in _kept:
		if not is_instance_valid(n) or not n.visible or not n.is_inside_tree(): continue   # quit221
		var bb := AABB(n.global_position, Vector3.ZERO)
		if n is VisualInstance3D: bb = n.global_transform * (n as VisualInstance3D).get_aabb()
		if bb.size.length() > max_size: continue
		bb = bb.grow(r)
		var p0 := a.lerp(b, 0.05); var p1 := a.lerp(b, 0.9)
		if bb.intersects_segment(p0, p1):
			n.visible = false
			out.append(n)
	return out

func unclear(nodes: Array) -> void:
	for n in nodes: if is_instance_valid(n): n.visible = true

## Strike the set: show the level again with its own environment.
func take() -> void:
	_kept.clear()
	for n in _struck:
		if is_instance_valid(n): n.visible = true
	_struck.clear()
	if _we and is_instance_valid(_we): _we.environment = _we_env
	queue_free()

## The set's own cinematic grade on top of the level's: a touch more contrast and saturation, a slightly lower
## exposure for richer highlights, and an earlier depth haze so far towers fall back (all post, no new lights).
func _grade(e: Environment) -> void:
	e.adjustment_enabled = true
	e.adjustment_contrast = e.adjustment_contrast * 1.06
	e.adjustment_saturation = e.adjustment_saturation * 1.05
	e.tonemap_exposure = e.tonemap_exposure * 0.97
	if e.fog_enabled:
		e.fog_depth_begin = minf(e.fog_depth_begin, 55.0)
		e.fog_depth_curve = 1.35
