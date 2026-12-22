extends Node
## soak258: long-session soak (`--soak258[=<game minutes>]`, default 60; headless, with --story-auto). Lives on the
## tree root, so it outlasts a quit-to-title + Continue (the scene reloads under it). It drives the session:
##   - story-auto runs the level up to the boss (story.gd stops there);
##   - then free roam: Vesk is moved to the next story zone every ROAM_EVERY s, a small fight (rollers and a hornet)
##     spawns by him every FIGHT_EVERY s and whatever is left of it is destroyed FIGHT_LEN s later;
##   - Vesk is knocked down (hull to 0: downed / revive) every DIE_EVERY s;
##   - every CONTINUE_EVERY s: quit to title (saves) and Continue (the scene reloads, autoloads stay).
## Every SAMPLE s (game time) it logs: objects, resources, nodes, orphan nodes, static memory, frame time (game ms
## per frame, process ms), audio players (and playing), particle emitters (and emitting), Timer nodes, live tweens,
## and per-kind node counts (class + script/name); at each 10 min mark the kinds that grew the most since 2 min.
## soak495: `--soak495-quits=<a>,<b>` quits at a random gap of a..b s instead (early quits, mid-build and mid-fight);
## `--soak495-fights` starts the small fights from the start (no story-auto); a frame longer than STALL s of real time is
## printed; before each reload and at the end soak495_census.gd lists dictionaries keyed by objects (and freed keys).
## At the end: the table at 0/10/30/60 min, the growth list and Godot's orphan list. `--soak258-drive=0` only logs.

const Tour := preload("res://scripts/level/soak496/soak496_tour.gd")   # soak496: `--soak496-cps`, and what a quit leaves running
const Loops := preload("res://scripts/level/soak496/soak496_loops.gd")
const Census := preload("res://scripts/level/soak495/soak495_census.gd")
const SAMPLE := 30.0
const ROAM_EVERY := 20.0
const FIGHT_EVERY := 75.0
const FIGHT_LEN := 25.0
const DIE_EVERY := 240.0
const STALL := 2.0
var CONTINUE_EVERY := 720.0

var minutes := 60.0
var drive := true
var t := 0.0
var since := { sample = 0.0, roam = 0.0, fight = 0.0, die = 0.0, cont = 0.0 }
var rows: Array = []
var base_kinds := {}
var last_kinds := {}
var frames := 0
var frame_ms := 0.0
var _fight: Array = []
var _fight_t := -1.0
var _zone_i := 0
var _reloads := 0
var _deaths := 0
var _fights := 0
var _done := false
var _a := OS.get_cmdline_user_args()
var reload_only := false
var tour := Tour.new(OS.get_cmdline_user_args())
var _quits := Vector2.ZERO   # soak495: random gap between quits
var _rng := RandomNumberGenerator.new()
var _toured := -1
var _wall := 0
var _orph := 1
var _busy := false           # soak495: a quit is under way (seams340 fades first, the reload is a few frames later)
var _statics := {}          # script path -> static var names (read from the source)
var _snaps: Array = []      # container sizes before each reload

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a:
		if a.begins_with("--soak258="): minutes = float(a.substr(10))
		if a == "--soak258-drive=0": drive = false
		if a.begins_with("--soak258-cont="): CONTINUE_EVERY = float(a.substr(15))
		if a == "--soak258-reload-only": reload_only = true
		if a.begins_with("--soak495-quits="):
			var q := a.get_slice("=", 1).split_floats(","); _quits = Vector2(q[0], q[1])
		if a.begins_with("--soak495-seed="): _rng.seed = int(a.get_slice("=", 1))
	if _quits != Vector2.ZERO: CONTINUE_EVERY = _rng.randf_range(_quits.x, _quits.y)
	if tour.on: CONTINUE_EVERY = tour.every
	_statics = _static_names()
	if _a.has("--soak495-where"): get_tree().node_removed.connect(Census.removed); get_tree().node_added.connect(Census.added)
	print("[soak258] start: %.0f game minutes, drive %s" % [minutes, drive])

func _process(dt: float) -> void:
	if _done: return
	var now := Time.get_ticks_msec()
	if _wall > 0 and now - _wall > STALL * 1000.0: print("[soak495] STALL %.1f s of real time in one frame at %.0f s (reloads %d, busy %s)" % [(now - _wall) / 1000.0, t, _reloads, _busy])
	_wall = now
	var gdt := dt
	t += gdt
	frames += 1
	frame_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	for k in since: since[k] += gdt
	if since.sample >= SAMPLE or rows.is_empty():
		since.sample = 0.0
		_sample()
	if drive and not _busy: _drive()
	_wall = maxi(_wall, Time.get_ticks_msec()) if _wall else 0   # (the logger's own counting is not a stall)
	if t >= minutes * 60.0: _finish()

func _story() -> Node:
	return Game.story if Game.story and is_instance_valid(Game.story) else null

func _drive() -> void:
	if Game.main == null or not is_instance_valid(Game.main) or Game.player == null or not is_instance_valid(Game.player): return
	var st := _story()
	var auto_on: bool = st != null and bool(st.get("debug_auto"))
	if get_tree().paused:
		# a menu or card is up (nothing else pauses a headless soak): close it like a player would
		var m: Node = Game.main.get_node_or_null("Menus")
		if m and m.has_method("_resume"): m.call("_resume")
		return
	# fights left over: destroy them after FIGHT_LEN
	if _fight_t >= 0.0 and t - _fight_t > FIGHT_LEN:
		for b in _fight: if is_instance_valid(b) and not b.get("dead") and b.has_method("die"): b.die(true)
		_fight.clear(); _fight_t = -1.0
	if since.die >= DIE_EVERY:
		since.die = 0.0
		if Game.combat and Game.combat.has_method("hurt_player"):
			Game.combat.hurt_player(999, null, true); _deaths += 1
			print("[soak258] %.0f s: Vesk knocked down (%d)" % [t, _deaths])
	if since.cont >= CONTINUE_EVERY:
		since.cont = 0.0
		_continue()
		return
	if tour.on:
		if since.cont >= 6.0 and _toured != _reloads: _toured = _reloads; tour.check(); tour.next()     # 6 s after a Continue: on to the next one
		return
	if reload_only: return
	if auto_on and t < 25.0 * 60.0 and not _a.has("--soak495-fights"): return     # story-auto is playing the level
	if since.roam >= ROAM_EVERY and st:
		since.roam = 0.0
		var zs: Array = st.get("zones")
		if not zs.is_empty():
			_zone_i = (_zone_i + 1) % zs.size()
			var z: Dictionary = zs[_zone_i]
			if z.has("rect"):
				var c: Vector2 = (z.rect as Rect2).get_center()
				Game.player.global_position = Vector3(c.x, float(z.get("y", 0.0)) + 0.3, c.y); Game.player.velocity = Vector3.ZERO
	if since.fight >= FIGHT_EVERY and _fight_t < 0.0:
		since.fight = 0.0
		var p: Vector3 = Game.player.global_position
		for i in 3:
			var kind := "hornet" if i == 2 else "roller"
			var b: Node3D = Game.main.spawn_bot(kind, p + Vector3(randf_range(-8, 8), 0.5, randf_range(-8, 8)))
			if b: _fight.append(b)
		_fight_t = t; _fights += 1

func _continue() -> void:
	var m: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if m == null or not m.has_method("_quit_to_title"): return
	_reloads += 1
	if _reloads == 1 or _reloads % 10 == 0: _snaps.append(_containers())     # soak498: not every reload, 100 KB each
	tour.pieces("before reload %d" % _reloads)
	print("[soak258] %.0f s: quit to title + Continue (%d)  static %.1f MB  objects %d  resources %d  tex %.1f MB  buf %.1f MB" % [t, _reloads, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
	_fight.clear(); _fight_t = -1.0
	if _reloads % 4 == 1: Census.run(get_tree(), _statics, self, "before reload %d" % _reloads)
	if _reloads == 2: Loops.run(get_tree(), _statics, self, "before reload 2")
	_busy = true
	var old := Game.main.get_instance_id()
	tour.quitting(get_tree())
	m.call("_quit_to_title")
	# wait for the new scene's menu (soak495: the quit fades to black first, so a fixed 6 frames pressed Continue on the old one)
	var m2: Node = null
	var t0 := Time.get_ticks_msec()
	while m2 == null and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
		if Game.main and is_instance_valid(Game.main) and Game.main.get_instance_id() != old: m2 = Game.main.get_node_or_null("Menus")
	for i in 6: await get_tree().process_frame
	if m2 == null or not is_instance_valid(m2): print("[soak495] RELOAD FAILED: no new menu after 120 s")
	else:
		tour.after_quit(get_tree(), _reloads)
		m2.call("_start", true)
	_busy = false
	since.cont = 0.0
	if _quits != Vector2.ZERO: CONTINUE_EVERY = _rng.randf_range(_quits.x, _quits.y)

func _kind(n: Node) -> String:
	var s: Script = n.get_script()
	var nm := String(n.name)
	if nm.begins_with("@"): nm = ""
	nm = nm.rstrip("0123456789_")
	var p := n.get_parent()
	var pn := String(p.name).rstrip("0123456789_") if p else ""
	if pn.begins_with("@"): pn = "@"
	return "%s:%s%s<%s" % [n.get_class(), (String(s.resource_path).get_file() + " ") if s else "", nm, pn]

func _sample() -> void:
	var kinds := {}
	var audio := 0; var playing := 0; var parts := 0; var emitting := 0; var timers := 0
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var k := _kind(n)
		kinds[k] = int(kinds.get(k, 0)) + 1
		if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
			audio += 1
			if n.get("playing"): playing += 1
		elif n is GPUParticles3D or n is CPUParticles3D:
			parts += 1
			if n.get("emitting"): emitting += 1
		elif n is Timer: timers += 1
	var row := {
		t = t, objects = int(Performance.get_monitor(Performance.OBJECT_COUNT)), resources = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		mem_mb = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, frame_ms = frame_ms / maxf(1.0, frames),
		audio = audio, playing = playing, parts = parts, emitting = emitting, timers = timers, tweens = get_tree().get_processed_tweens().size(),
		reloads = _reloads, deaths = _deaths, fights = _fights }
	frames = 0; frame_ms = 0.0
	rows.append(row)
	if row.orphans != _orph and t > 0.0: Census.orphans("at %.0f s" % t)     # soak495: who they are, each time the count changes
	_orph = row.orphans
	print("[soak258] %5.1f min  obj %d  res %d  nodes %d  orphans %d  mem %.0f MB  proc %.2f ms  audio %d (%d on)  particles %d (%d on)  timers %d  tweens %d  reloads %d deaths %d fights %d" % [t / 60.0, row.objects, row.resources, row.nodes, row.orphans, row.mem_mb, row.frame_ms, audio, playing, parts, emitting, timers, row.tweens, _reloads, _deaths, _fights])
	if base_kinds.is_empty() and t >= 120.0: base_kinds = kinds
	last_kinds = kinds
	if not base_kinds.is_empty() and int(t / 60.0) % 10 == 0 and fmod(t, 600.0) < SAMPLE: _growth("%.0f min" % (t / 60.0))

func _growth(tag: String) -> void:
	var d := []
	for k in last_kinds:
		var g := int(last_kinds[k]) - int(base_kinds.get(k, 0))
		if g >= 5: d.append([g, k])
	d.sort_custom(func(a, b): return a[0] > b[0])
	print("[soak258] growth since 2 min at %s (top 20):" % tag)
	for e in d.slice(0, 20): print("[soak258]   +%d  %s" % e)

func _finish() -> void:
	_done = true
	Census.run(get_tree(), _statics, self, "end")
	Loops.run(get_tree(), _statics, self, "end")
	tour.done()
	_container_growth()
	_growth("end")
	print("[soak258] TABLE min | objects | resources | nodes | orphans | static MB | proc ms | audio (on) | particles (on) | timers | tweens")
	for want in [0.0, 2.0, 10.0, 20.0, 30.0, 45.0, 60.0, minutes]:
		var best = null
		for r in rows: if best == null or absf(r.t / 60.0 - want) < absf(best.t / 60.0 - want): best = r
		if best and absf(best.t / 60.0 - want) < 1.0:
			print("[soak258] TABLE %.0f | %d | %d | %d | %d | %.0f | %.2f | %d (%d) | %d (%d) | %d | %d" % [best.t / 60.0, best.objects, best.resources, best.nodes, best.orphans, best.mem_mb, best.frame_ms, best.audio, best.playing, best.parts, best.emitting, best.timers, best.tweens])
	var ids := Node.get_orphan_node_ids()
	print("[soak258] orphan nodes: %d" % ids.size())
	for id in ids.slice(0, 40):
		var o := instance_from_id(id) as Node
		if o: print("[soak258]   orphan %s '%s' script %s text '%s' children %d" % [o.get_class(), o.name, (o.get_script() as Script).resource_path if o.get_script() else "-", String(o.get("text")) if "text" in o else "", o.get_child_count()])
	get_tree().quit()

## static vars of every script (they outlive a scene reload) and script vars of the autoloads
func _static_names() -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("(?m)^static var ([A-Za-z_0-9]+)")
	var dirs: Array = ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d): dirs.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"): continue
			var path := d + "/" + f
			var src := FileAccess.get_file_as_string(path)
			var names: Array = []
			for m in re.search_all(src): names.append(m.get_string(1))
			if not names.is_empty(): out[path] = names
	return out

func _size(v) -> int:
	if v is Dictionary or v is Array: return v.size()
	if v is PackedByteArray or v is PackedInt32Array or v is PackedInt64Array or v is PackedFloat32Array or v is PackedFloat64Array or v is PackedStringArray or v is PackedVector2Array or v is PackedVector3Array or v is PackedColorArray: return v.size()
	return -1

func _containers() -> Dictionary:
	var out := {}
	for path in _statics:
		if not ResourceLoader.has_cached(path): continue
		var sc: Script = ResourceLoader.get_cached_ref(path)
		if sc == null: continue
		for nm in _statics[path]:
			var n := _size(sc.get(nm))
			if n >= 0: out["%s::%s" % [path.get_file(), nm]] = n
	for c in get_tree().root.get_children():
		if c == self or c == Game.main: continue
		for p in c.get_property_list():
			if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			var n := _size(c.get(p.name))
			if n >= 0: out["%s.%s" % [c.name, p.name]] = n
	return out

func _container_growth() -> void:
	if _snaps.size() < 2: return
	var a: Dictionary = _snaps[0]
	var b: Dictionary = _snaps[_snaps.size() - 1]
	var d := []
	for k in b:
		var g := int(b[k]) - int(a.get(k, 0))
		if g > 0: d.append([g, k, int(a.get(k, 0)), int(b[k])])
	d.sort_custom(func(x, y): return x[0] > y[0])
	print("[soak258] containers that grew between reload 1 and reload %d (static vars of scripts, autoload vars):" % (_reloads - _reloads % 10))
	for e in d.slice(0, 40): print("[soak258]   +%d  %s  (%d -> %d)" % e)
	# at reload 1, 10, 20 ..., the biggest ones, to see steady growth
	for e in d.slice(0, 8):
		var line := ""
		for sn in _snaps: line += "%d " % int(sn.get(e[1], 0))
		print("[soak258]   %s per reload: %s" % [e[1], line])
