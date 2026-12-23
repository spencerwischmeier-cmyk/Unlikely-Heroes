extends Node
## o638 (2026-12-22): what the story still made for the first time in the frame it was needed, plaza to boss, found with
## spike294's logger, a script profiler that stops on slow frames and a log of every kept shape that grows during play.
## `--no-o638` = off; PC only.
##   CRANKS  the turbine and dish zones put up three crank switches (crank179, 43 pieces each) in the frame Vesk walks in.
##           The cranks are put together ahead, one every few frames, and switch_target.gd takes a ready one.
##   LINES   the story's own voice lines were read from disk in the frame they are said, up to five in one frame when a zone
##           is won. They are read ahead on the engine's loader threads and kept (about 1.5 MB).
##   PROPS   life513's pet and bun cart were one 15 ms step each in o625: a part a frame now.
##   SEARCH  spike504's sliced search ended with one long frame that sorted out what had gone meanwhile (the Yard Gate and
##           Crew Chief fights search every 3 s): that is sliced too.
##   LISTS   clip231 threw away its list of every mesh near the crowd in one frame (18 ms): let go a few a frame.
## Nothing is shown or played early and no random number is used; what is asked for sooner is made on the spot as before.
## `--o638-log` prints each step; `--o638-check` also makes the props again in one go and compares.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o638") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--o638-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--o638-log")
const WAIT := 6.0            # s after the level is built
const GAP := 4               # frames between two steps
const SPREAD := ["pet", "cart"]
static var listing := false  # life513's part lists are being noted, not built
static var noted := {}       # key -> parts
static var _cranks: Array = []
static var _bin: Array = []  # long lists nobody needs any more

var _lines: Array = []       # the voice lines, so they stay in memory

## a crank that is ready to stand somewhere, or null
static func crank() -> Node3D:
	while not _cranks.is_empty():
		var c = _cranks.pop_back()
		if is_instance_valid(c): return c
	if ON and LOG: print("[o638] a crank made on the spot")
	return null

## takes over a long list whose owner is done with it (the owner must drop its own)
static func let_go(a: Array) -> void:
	_bin.append(a)

func _ready() -> void:
	_run()

func _process(_dt: float) -> void:
	if _bin.is_empty(): return
	var a: Array = _bin.back()
	var t0 := Time.get_ticks_usec()
	while not a.is_empty() and Time.get_ticks_usec() - t0 < 700: a.resize(maxi(a.size() - 500, 0))
	if a.is_empty(): _bin.pop_back()

func _exit_tree() -> void:
	for c in _cranks: if is_instance_valid(c): c.free()
	_cranks.clear(); _bin.clear()

func _run() -> void:
	if not await F.wait(self, WAIT): return
	var zones: Array = Game.level.zones if Game.level else []
	if not await _make_cranks(zones): return
	if not await _props(): return
	await _read(zones)

func _gap() -> bool:
	for i in GAP: if not await F.frame(self): return false
	while V176.fight_on(): if not await F.frame(self): return false
	return true

func _make_cranks(zones: Array) -> bool:
	var C: GDScript = load("res://scripts/level/crank179/crank_prop.gd")
	if not C.enabled(): return true
	var from := int(Game.story.index) if Game.story else 0
	var n := 0
	for i in range(maxi(from, 0), zones.size()): if zones[i].get("kind", "") == "activate": n += (zones[i].get("switches", []) as Array).size()
	for i in n:
		if not await _gap(): return false
		var t0 := Time.get_ticks_usec()
		var c: Node3D = C.new()
		c.visible = false
		add_child(c); remove_child(c)      # (in and out: a node puts itself together when it enters the tree)
		c.visible = true
		_cranks.append(c)
		_say("crank %d" % i, t0)
	return true

## life513's dearest props, a part a frame
func _props() -> bool:
	var X: GDScript = load("res://scripts/level/life513/life513.gd")
	var P: GDScript = load("res://scripts/level/life/life_props.gd")
	if not X.on(): return true
	for key in SPREAD:
		if X._meshes.has(key): continue
		listing = true; (P.call(key) as Node).free(); listing = false
		var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray()
		var parts: Array = noted[key]
		for k in parts.size() + 1:
			if not await F.frame(self): return false
			while V176.fight_on(): if not await F.frame(self): return false
			if X._meshes.has(key): break          # made on the spot meanwhile
			var t0 := Time.get_ticks_usec()
			X.open(key)
			X._v = v; X._n = n; X._c = c
			if k < parts.size():
				v = PackedVector3Array(); n = PackedVector3Array(); c = PackedColorArray()
				X.part(key, k, parts[k])
				v = X._v; n = X._n; c = X._c
				X.open(key)
			else: X.close(key)
			_say("%s %d" % [key, k], t0)
		if CHECK: _check(X, key, parts)
	noted.clear()
	return true

func _check(X: GDScript, key: String, parts: Array) -> void:
	var was: ArrayMesh = X._meshes[key]
	X._meshes.erase(key)
	var again: ArrayMesh = X.mesh(key, parts)
	X._meshes[key] = was
	print("[o638-check] %s %s: %d corners" % ["PASS" if var_to_bytes(was.surface_get_arrays(0)) == var_to_bytes(again.surface_get_arrays(0)) else "FAIL", key, was.surface_get_array_len(0)])

## every voice line the zones name, from the one Vesk is in on
func _read(zones: Array) -> void:
	var ids := {}
	for i in range(maxi(int(Game.story.index) if Game.story else 0, 0), zones.size()): _ids(zones[i], ids)
	for id in ["sp_drum_1", "sp_drum_2", "sp_drum_3", "sp_lift_1", "sp_lift_2", "sp_gate_1", "sp_gate_rumble", "sp_gate_done"]: ids[id] = true
	var bytes := 0
	for id in ids:
		if not Snd.has_voice(id): continue
		if not await _gap(): return
		var path := Snd.vpath(id)
		if preload("res://scripts/level/o838/o838.gd").ask(path) != OK: continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: if not await F.frame(self): return
		_lines.append(ResourceLoader.load_threaded_get(path))
		if LOG: bytes += FileAccess.get_size(path) if FileAccess.file_exists(path) else 0
	if LOG: print("[o638] %d voice lines kept, %.1f MB" % [_lines.size(), bytes / 1e6])

static func _ids(v: Variant, out: Dictionary) -> void:
	if v is Dictionary: for k in v: _ids(v[k], out)
	elif v is Array: for x in v: _ids(x, out)
	elif v is String and v != "" and v.is_valid_identifier(): out[v] = true

func _say(what: String, t0: int) -> void:
	if LOG: print("[o638] %s %.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])
