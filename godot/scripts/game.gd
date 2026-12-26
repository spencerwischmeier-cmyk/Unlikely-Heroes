extends Node
## Autoloaded as Game. The shared hub every system talks through, so parts of the game stay
## independent: gameplay emits events here, and the story, HUD, Dodger, shop and save system listen.
##
## Rules for new code: don't reach into another system's script; emit or listen on Game instead.
## References to the live scene (player, combat, level, hud, story) are filled in by main.gd.

# ---- events ----
signal bot_killed(bot: Node, pos: Vector3, kind: String)   # any enemy destroyed
signal player_hurt(hull: int)
signal player_hit_from(pos: Vector3)                       # where a hit came from (HUD damage arrows)
signal player_fell
signal player_respawned(pos: Vector3)
signal player_downed                                       # hull ran out (systems/knockout.gd fades out and revives)
signal bot_hit(bot: Node, amount: float)   # any damage landed on an enemy or the boss (systems/hit_chain.gd)
signal slam_landed(hit: bool)   # Vesk's air slam hit the ground (combat.slam_wave)
signal shot_parried        # a wrench swing batted an enemy shot back (combat._parry)
signal close_call          # a dash through an enemy shot (combat._close_call)
signal zone_entered(id: String)
signal zone_cleared(id: String)
signal objective_set(id: String, text: String)           # the current main objective
signal objective_done(id: String)
signal checkpoint_reached(pos: Vector3)
signal progress_restored(zone_ids: Array)                 # Continue: these zones were already done in the save
signal boss_started(boss_name: String)
signal boss_health(boss_name: String, frac: float)
signal boss_defeated(boss_name: String)
signal combat_event(kind: String, at: Vector3)            # plated_seen, plated_crack, plated_smash, boss_phase2, boss_quake, final_blow
signal nuts_changed(total: int)
signal item_unlocked(id: String)                           # weapon, gadget or upgrade id
signal collectible_found(kind: String, id: String)       # "washer", "page", "gripe" ...
signal cutscene_started(id: String)
signal cutscene_finished(id: String)
signal level_complete(level_id: String)

# ---- live scene references (set by main.gd) ----
var main: Node3D
var player: CharacterBody3D
var cam: Node3D
var combat: Node3D
var level: Node3D
var hud: CanvasLayer
var story: Node

## True while a cutscene or menu owns the screen: player input and bot AI should pause.
var input_locked := false

## Player options set from the settings menu (menus.gd). The defaults are the game as tuned.
## difficulty: 0 Relaxed, 1 Normal, 2 Spicy (combat.gd reads it through combat.diff()).
var difficulty := 1
var shake_scale := 1.0          # screen shake: 0 off, 0.5 low, 1 full
var hitstop_reduced := false    # hit-stop and slow-mo shortened and softened
var reduce_flash := false       # boss alarm strobes and the Chief's beacon pulse slowly instead
## intro37 (flash safety): with reduce_flash on, every bot / boss glow that used to blink or strobe goes through glow()
## and light(): the value is capped and can only change so fast (a square-wave blink becomes a soft swell, a pop becomes
## a quick fade-up). With reduce_flash off they set the value exactly as before. `--no-flash37` turns the limiter off.
const GLOW_CAP := 8.0           # reduced: brightest emission multiplier
const GLOW_RATE := 9.0          # reduced: emission change per second
const LIGHT_CAP := 2.5
const LIGHT_RATE := 6.0
var flash37 := not OS.get_cmdline_user_args().has("--no-flash37")

func glow(m: StandardMaterial3D, v: float) -> void:
	if m == null: return
	if not reduce_flash or not flash37:
		if m.emission_energy_multiplier != v: m.emission_energy_multiplier = v      # o696: each write uploads the material again
		return
	var cur := m.emission_energy_multiplier
	var step := GLOW_RATE * maxf(get_process_delta_time(), 1.0 / 240.0)
	m.emission_energy_multiplier = clampf(minf(v, GLOW_CAP), cur - step, cur + step)

func light(l: Light3D, v: float) -> void:
	if l == null: return
	if not reduce_flash or not flash37:
		if l.light_energy != v: l.light_energy = v
		return
	var cur := l.light_energy
	var step := LIGHT_RATE * maxf(get_process_delta_time(), 1.0 / 240.0)
	l.light_energy = clampf(minf(v, LIGHT_CAP), cur - step, cur + step)

## A one-off change (not set again every frame): reduced, it eases there over `secs` instead of jumping.
func glow_to(m: StandardMaterial3D, v: float, secs := 0.5) -> void:
	if m == null: return
	if not reduce_flash or not flash37: m.emission_energy_multiplier = v; return
	create_tween().tween_property(m, "emission_energy_multiplier", minf(v, GLOW_CAP), secs)

## reduced flashing (and the limiter on): one-off flash pops (explosion lights, white bursts) are left out
func calm() -> bool:
	return reduce_flash and flash37

# ---- progress that is saved ----
const FRESH := {
	"nuts": 0,
	"unlocked": {"arc_lancer": true},   # weapons / gadgets / upgrades owned
	"collected": {},                       # "<level>:<kind>:<id>": true
	"completed": {},                       # "<level>:<objective id>": true
	"level": "skyharbor",
	"checkpoint": -1,
}
var data := FRESH.duplicate(true)
## `--save=<name>` keeps this run's progress in user://<name>.json instead (tests running side by side).
## (o771: a save may still be on its way to the disk, so whoever asks where the file is waits for it first)
var SAVE_PATH := _save_path():
	get: O771.flush(); return SAVE_PATH
	set(v): SAVE_PATH = v; _path = v
var _path := _save_path()
const O771 := preload("res://scripts/level/o771/o771.gd")

## o771: the way out of the game: what was saved is on the disk, and anything saved from here on is written on the spot
func _exit_tree() -> void:
	O771.flush(); O771.ON = false

static func _save_path() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="): return "user://%s.json" % a.substr(7).get_file().get_basename()
	return "user://save.json"

## `--mem-log`: print static memory (MB) and object/resource counts every 2 s, plus any frame that grows memory
## by more than 8 MB (read with the log lines around it to see who allocated it). For memory hunts on phones.
var _mem_last := 0

func _ready() -> void:
	preload("res://scripts/level/f1148/f1148.gd").at_close()   # f1148: no crash when the game closes while a search through the level is waiting
	preload("res://scripts/level/load246/load246.gd").start(); get_tree().process_frame.connect(preload("res://scripts/level/load246/load246.gd").at_title, CONNECT_ONE_SHOT)   # load246: threaded preload
	preload("res://scripts/level/load312/load312.gd").start(); get_tree().process_frame.connect(preload("res://scripts/level/load312/load312.gd").at_title, CONNECT_ONE_SHOT)   # load312: threaded script compiles
	preload("res://scripts/level/load312/load312_prof.gd").start(get_tree())   # load312 probe (--load312-prof)
	preload("res://scripts/level/compile459/compile459.gd").start(get_tree())   # compile459: play-time script compiles
	set_physics_process(false)
	# the checks that sample the built world (cam92 spots, react71/inter101 props) must see the same scatter every run:
	# `--seed=N` pins the global RNG, and these tests imply a seed
	var seeded := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): seed(int(a.substr(7))); seeded = true
	if not seeded:
		for a in OS.get_cmdline_user_args():
			if a == "--cam92-test": seed(92)
			elif a == "--crowd123-test": seed(123)
			elif a in ["--react71-test", "--inter101-test", "--weapon-test"]: seed(112)
	if not OS.get_cmdline_user_args().has("--mem-log"): return
	_mem_last = OS.get_static_memory_usage()
	if _mem_last == 0: _mem_last = 1   # web: no count, mem_mark prints the step names (web/memtest.js --fine)
	_mark_last = _mem_last
	print("[mem] engine and autoloads: %.1f MB" % (_mem_last / 1e6))
	# the first frames split by stage (physics step, process, draw): who allocates once the level is up
	var tree := get_tree()
	for sig in [[tree.physics_frame, "physics"], [tree.process_frame, "process"], [RenderingServer.frame_pre_draw, "pre-draw"], [RenderingServer.frame_post_draw, "draw"]]:
		(sig[0] as Signal).connect(func(): if Engine.get_process_frames() < _mark_frames_until: mem_mark("frame %d %s" % [Engine.get_process_frames(), sig[1]]))
	var t := Timer.new(); t.wait_time = 2.0; t.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(t); t.start()
	t.timeout.connect(func(): print("[mem] t=%.0f static %.1f MB  peak %.1f MB  objects %d  resources %d  nodes %d" % [
		Time.get_ticks_msec() / 1000.0, OS.get_static_memory_usage() / 1e6, OS.get_static_memory_peak_usage() / 1e6,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]))
	# phase markers for web/memtest.js (which heap growth belongs to which cutscene)
	cutscene_started.connect(func(id): print("[mem] cutscene start %s  static %.1f MB" % [id, OS.get_static_memory_usage() / 1e6]))
	cutscene_finished.connect(func(id): print("[mem] cutscene end %s  static %.1f MB" % [id, OS.get_static_memory_usage() / 1e6]))
	set_process(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# runs after every other node's physics callbacks: splits the scripts' work from the physics step
	process_physics_priority = 1 << 30
	set_physics_process(true)

## `--mem-log`: one line per build step (main, systems, level areas) with the memory it added. The web
## build cannot count its memory: it prints the step names, for web/memtest.js to place heap growths.
var _mark_last := 0
var _mark_frames_until := 4   # the first frames, and the first few after New Game, are split by stage
func mem_mark(tag: String) -> void:
	preload("res://scripts/level/load244/load244_log.gd").mark(tag)   # load244: timed build steps (--load244-log)
	if _mem_last == 0: return
	if tag.begins_with("New Game"): _mark_frames_until = Engine.get_process_frames() + 12
	var m := OS.get_static_memory_usage()
	if m == 0:
		# mem104: the web heap size right now (exact with memtest --fine), so each step shows what it cost
		var h = JavaScriptBridge.eval("(window.__mems && window.__mems.length ? Math.max(...window.__mems.map(m => m.buffer.byteLength)) : 0)", true) if OS.has_feature("web") else 0
		print("[mem] step %s%s" % [tag, (" heap %d" % int(float(h) / 1048576.0)) if h else ""]); return
	if absi(m - _mark_last) > 2_000_000: print("[mem] %s: %+.1f MB -> %.1f MB" % [tag, (m - _mark_last) / 1e6, m / 1e6])
	_mark_last = m

func _physics_process(_dt: float) -> void:
	if _mem_last != 0 and Engine.get_process_frames() < _mark_frames_until:
		mem_mark("frame %d physics scripts" % Engine.get_process_frames())

func _process(_dt: float) -> void:
	if _mem_last <= 1: return
	var m := OS.get_static_memory_usage()
	# (the level's build before frame 0 is listed step by step by mem_mark, not as one frame)
	if absi(m - _mem_last) > 8_000_000 and Engine.get_process_frames() > 0:
		print("[mem] frame %d: %+.1f MB -> %.1f MB" % [Engine.get_process_frames(), (m - _mem_last) / 1e6, m / 1e6])
	_mem_last = m

func add_nuts(n: int) -> void:
	data.nuts = maxi(0, int(data.nuts) + n); nuts_changed.emit(data.nuts)

func spend_nuts(n: int) -> bool:
	if int(data.nuts) < n: return false
	add_nuts(-n); return true

func nuts() -> int:
	return int(data.nuts)

func unlock(id: String) -> void:
	if data.unlocked.get(id, false): return
	data.unlocked[id] = true; item_unlocked.emit(id); save()

func has(id: String) -> bool:
	return data.unlocked.get(id, false)

func collect(kind: String, id: String) -> bool:
	var key := "%s:%s:%s" % [data.level, kind, id]
	if data.collected.get(key, false): return false
	data.collected[key] = true; collectible_found.emit(kind, id); save(); return true

func is_collected(kind: String, id: String) -> bool:
	return data.collected.get("%s:%s:%s" % [data.level, kind, id], false)

func complete(objective_id: String) -> void:
	data.completed["%s:%s" % [data.level, objective_id]] = true
	objective_done.emit(objective_id)

func is_complete(objective_id: String) -> bool:
	return data.completed.get("%s:%s" % [data.level, objective_id], false)

func say(id: String, interrupt := false) -> float:
	return Snd.voice(id, interrupt)

func save() -> void:
	preload("res://scripts/level/save207/save207.gd").write(_path, data)     # save207: side file + swap, wallet as of a quit now

func load_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH): return false
	var d = preload("res://scripts/level/save207/save207.gd").read(SAVE_PATH)     # save207: old / cut-short saves mended
	if d is Dictionary:
		for k in d: data[k] = d[k]
		return true
	return false

## Back to a blank game in memory (New Game, and Quit to Title so the reloaded scene builds from nothing
## until Continue loads the file). In place: every key any system added (side_jobs, sec_hints, ...) goes too.
func reset_data() -> void:
	data.clear(); data.merge(FRESH.duplicate(true))

func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
