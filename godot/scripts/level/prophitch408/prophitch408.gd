extends Node
## prophitch408 (2026-12-14): a prop reaction (react44/react73 kick, ring, pop, splash, the same call a shot, a dash, a
## landing, a wrench slam or a blast makes) no longer hitches on its sound. `--no-prophitch408` = off.
## Measured with a per-step timer (dev patch: /mnt/project-files/manager/prophitch408/p408_instrument.patch) over
## blast393's `--blast393-cost --b393-burst` and story-auto, on the loaded cloud box: a reaction's time was almost all
## its sound, not the prop (`--prophitch408-log` prints what was swapped):
##   - PLAY   AudioStreamPlayer3D.play() on an Ogg Vorbis stream builds a new Vorbis decoder each time (setup
##            headers, codebooks): 0.6-1.0 ms per sound, every time, and a kick or a pop plays one or two. The
##            prop's own work (floor ray, wake, spin) is 5-25 us.
##   - LOAD   the first time each sound was heard it was also loaded from disk inside the reaction (Snd loads lazily):
##            +0.3-0.9 ms once per sound and variant.
## Fix (no change to what is heard or how props move):
##   - on the PC tier the props' short one-shots (and the variants Snd picks among) are decoded once, on a worker
##     thread while the level settles, into plain 16-bit PCM streams (AudioStreamWAV, mono when the file is) at the
##     mixer's own rate, and swapped into Snd's table under the same names: starting a PCM playback is a copy, not a
##     decoder (burst: a blast's prop reaction p90 1.6 ms -> 0.4 ms; play() 0.7-0.9 ms -> ~10 us). Same samples, same
##     pitch/volume/pool/occlusion path. Clips over 3 s are left alone. 38 files, 3.4 MB of PCM.
##   - sndpcm412: the same swap also takes the game's most-played short one-shots (shots, hits, pickups, footsteps,
##     enemy and machine sounds; list and budget in sndpcm412.gd, `--no-sndpcm412`): 174 files, 15.7 MB in all.
##   - phones / web: no decode (memory); the same sounds are just loaded early, one per frame, so none loads mid-hit
##     (with sndpcm412: 175 Ogg files, 2.5 MB on disk).
## fixquit412 (beta pass 58): quitting while the decode ran hung for good (headless runs: tuneup-test, upgrade-test).
## Cause (gdb): the decode thread was blocked on the AudioServer lock, which the main thread held: mix_guard.gd (headless
## only) holds it from the end of each frame to the start of the next, and a quit tears the tree down inside that
## window, so _exit_tree's wait on the worker never returned. Now: the decode runs on a Thread of its own over a Job
## (its own copy of the list; no node, Snd, AudioServer call or static state touched) that checks a cancel flag before
## every file and every 2048-frame chunk; leaving the tree (reload, Quit to Title, quit) cancels it, has the mix guard
## let the lock go, joins it (one chunk at most), installs what was already decoded, and a later level (a reload)
## picks up the rest.
## Players already come from Snd's pools (nothing is created per reaction); FX bursts are pooled and their materials
## cached already (fx.gd), so those were left as they were.
const Device := preload("res://scripts/device.gd")
const S83 := preload("res://scripts/level/snd83/snd83.gd")
const S412 := preload("res://scripts/level/prophitch408/sndpcm412.gd")   # sndpcm412: the frequent one-shots too
const MAX_LEN := 3.0

static var ON := not OS.get_cmdline_user_args().has("--no-prophitch408")
static var _done := false          # Snd is an autoload: the swap lasts the session, once is enough
static var stats := { decoded = 0, loaded = 0, bytes = 0, skipped = 0, us = 0, peak_us = 0 }

## every name a prop reaction asks Snd for (prop_sounds.gd, react44.gd, react73.gd), before aliasing
const NAMES := ["s50_can_tumble", "s50_bucket_clang", "s50_crate_thud", "s50_foliage_rustle", "s50_lantern_creak",
	"s50_splash", "impact_metal", "impact_wood", "armor_tink", "debris", "mk_lantern_clink", "os_leaves", "os_bell",
	"os_chime", "os_flagsnap", "a35_rope_creak", "mk_awning_boing_1", "mk_awning_boing_2", "mk_awning_boing_3",
	"hr_panel_pop_1", "hr_panel_pop_2", "hr_panel_pop_3", "patch_bubble_pop_1", "crate_break"]

var _log := OS.get_cmdline_user_args().has("--prophitch408-log")
var _pc := Device.tier() == "pc"
var _todo: Array = []              # [name, path or AudioStream] still to load / decode
var _task := -1
var _job: Job = null               # fixquit412: the worker's own state
var _thread: Thread = null         # fixquit412: a thread of its own, not a WorkerThreadPool task
var _out: Array = []               # [name, AudioStream, AudioStreamWAV or null], from the job once it is done
var _collected := false
var _got := 0                      # how many of _todo have been collected
var _asked := 0                    # how many of _todo have had load_threaded_request
var _wait := 2                     # frames before starting

func _init() -> void:
	name = "Prophitch408"

func _ready() -> void:
	if not ON or _done: set_process(false); return
	_done = true
	var seen := {}
	var want: Array = NAMES.duplicate()
	if S412.ON:
		want.append_array(S412.FREQ)
		var steps: Array = []
		for g in Snd.groups: if String(g).begins_with("step_"): steps.append(g)
		steps.sort()
		want.append_array(steps)
	for n0 in want:
		var n: String = S83.alias(n0, 0.0)[0]
		var fam: Array = (Snd.groups.get(n, []) as Array).duplicate()
		if Snd.streams.has(n) and not fam.has(n): fam.append(n)
		fam.sort()
		for c in fam:
			if S412.ON and S412.LOOPED.has(c): continue
			if not seen.has(c) and Snd.streams.has(c): seen[c] = true; _todo.append([c, Snd.streams[c]])

func _process(_dt: float) -> void:
	if _wait > 0: _wait -= 1; return
	var t0 := Time.get_ticks_usec()
	if not _pc:
		# phones / web: no decode, no thread; load one file a frame so none loads inside a reaction
		if _todo.is_empty(): _finish(); return
		Snd.stream(String(_todo.pop_front()[0])); stats.loaded += 1
		_acct(t0, "phone load")
		return
	if _task == -1:
		if _todo.is_empty(): _finish(); return
		# the files are read on the engine's loader threads (load_threaded_*: a plain load() from a worker thread
		# leaves one loader token per file alive until exit, the "ObjectDB instances leaked" warning)
		if _asked < _todo.size():      # ask for the files a few a frame too
			var n := 0
			while _asked < _todo.size() and n < 4:
				var j: Array = _todo[_asked]; _asked += 1
				if j[1] is String: preload("res://scripts/level/o838/o838.gd").ask(j[1]); n += 1
			_acct(t0, "request")
			return
		# collect the loaded files a few a frame, then start the decode on a frame of its own
		while _got < _todo.size():
			var j: Array = _todo[_got]
			if j[1] is String:
				if ResourceLoader.load_threaded_get_status(j[1]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: break
				j[1] = ResourceLoader.load_threaded_get(j[1])
			_got += 1
			if Time.get_ticks_usec() - t0 > 300: break
		if _got < _todo.size() or not _collected:
			_collected = _got >= _todo.size()
			_acct(t0, "collect")
			return
		_job = Job.new(); _job.todo = _todo.duplicate(true); _job.rate = int(AudioServer.get_mix_rate())
		for a in OS.get_cmdline_user_args(): if a.begins_with("--fixquit412-slow="): _job.slow_ms = int(a.substr(18))
		_thread = Thread.new()
		_thread.start(_run.bind(_job), Thread.PRIORITY_LOW)
		_task = 0
		_acct(t0, "start task")
		return
	if _task >= 0 and _thread.is_alive(): return
	if _task >= 0:
		_thread.wait_to_finish(); _thread = null; _task = -3     # (it has returned: no wait)
		_out = _job.take(); stats.loaded += _out.size(); _job = null
	# swap into Snd's table a few a frame (a fight may already be on)
	while not _out.is_empty() and Time.get_ticks_usec() - t0 < 300: _put(_out.pop_back())
	_acct(t0, "install")
	if _out.is_empty(): _todo.clear(); _finish()

## the level going away (a reload, Quit to Title, or quitting the game) while the worker runs: never wait for it
## (fixquit412). Cancel it, keep what it has finished, and let the next level's Prophitch408 do the rest.
func _exit_tree() -> void:
	if not ON or not is_processing() and _out.is_empty() and _job == null: return
	var rest := false            # work left undone: a later level (a reload) starts it again
	if _job != null:
		_job.cancel = true
		# the thread reads `cancel` before every file and every 2048-frame chunk and needs nothing from this thread, so
		# this join returns within one chunk (it is not a pool task: no queue, no other task can hold it up)
		var t0 := Time.get_ticks_usec()
		# the decode needs the mixer lock, and headless runs' mix guard holds it from the end of a frame to the start of
		# the next: on quit the tree is torn down inside that window, so it is let go first (or this join never returns)
		var g: Node = Snd.get_node_or_null("MixGuard") if is_instance_valid(Snd) else null
		if g != null and g.has_method("release"): g.release()
		if _thread != null: _thread.wait_to_finish(); _thread = null
		_out.append_array(_job.take())     # the clips it finished (the one in hand is dropped)
		rest = _out.size() < _job.todo.size()
		if _log: print("[prophitch408] left the tree while decoding: cancelled and joined in %d us, %d of %d clips kept" % [Time.get_ticks_usec() - t0, _out.size(), _job.todo.size()])
		_job = null; _task = -2
	elif _task == -1:
		# files asked for, not collected yet: collect the ones already loaded (an unfinished one is not waited for)
		for i in mini(_asked, _todo.size()):
			var j: Array = _todo[i]
			if j[1] is String and ResourceLoader.load_threaded_get_status(j[1]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS: ResourceLoader.load_threaded_get(j[1])
		rest = not _todo.is_empty()
	for r in _out: _put(r)
	_out.clear(); _todo.clear()
	if rest: _done = false

func _put(r: Array) -> void:
	var c: String = r[0]
	if not Snd.streams.has(c): return
	if r[2] != null:
		Snd.streams[c] = r[2]
		stats.decoded += 1; stats.bytes += (r[2] as AudioStreamWAV).data.size()
	else:
		if r[1] != null and Snd.streams[c] is String: Snd.streams[c] = r[1]
		stats.skipped += 1

## main-thread time, in total and the most in one frame
func _acct(t0: int, what := "") -> void:
	var d := Time.get_ticks_usec() - t0
	if _log and d > 1000: print("[prophitch408] %s took %d us" % [what, d])
	stats.us += d; stats.peak_us = maxi(int(stats.peak_us), d)

func _finish() -> void:
	set_process(false)
	if _log: print("[prophitch408] reaction sounds ready: ", stats)

## worker thread (PC): each loaded clip played through its own new playback (nothing shared with the mixer) into PCM at
## the mix rate. fixquit412: the task touches only its job (no node, no Snd, no AudioServer, no static state); results
## are handed over under a mutex; `cancel` is read per file and per chunk.
class Job extends RefCounted:
	var todo: Array = []
	var rate := 44100
	var cancel := false
	var slow_ms := 0          # test: `--fixquit412-slow=<ms>` sleeps this long before each file (a long decode to quit into)
	var _m := Mutex.new()
	var _res: Array = []
	func give(r: Array) -> void:
		_m.lock(); _res.append(r); _m.unlock()
	## what is finished so far (taken: the job keeps nothing it has handed over)
	func take() -> Array:
		_m.lock(); var r := _res; _res = []; _m.unlock()
		return r

## the thread's function (the bound job is held by the callable until it returns)
static func _run(job: Job) -> void:
	var used := 0
	for j in job.todo:
		if job.cancel: break
		for k in job.slow_ms / 10: if not job.cancel: OS.delay_msec(10)
		if job.cancel: break
		var s = j[1]
		var w: AudioStreamWAV = null
		if s is AudioStream and (s is AudioStreamOggVorbis or s is AudioStreamMP3) and (s as AudioStream).get_length() <= MAX_LEN \
				and used < S412.BUDGET:
			w = decode(s, job.rate, job)
			if job.cancel: break
			if w != null:
				if used + w.data.size() > S412.BUDGET: w = null; used = S412.BUDGET   # the list is ranked: stop here
				else: used += w.data.size()
		job.give([j[0], s if s is AudioStream else null, w])

static func decode(s: AudioStream, rate: int, job: Job = null) -> AudioStreamWAV:
	var pb := s.instantiate_playback()
	if pb == null: return null
	pb.start(0.0)
	var frames := PackedVector2Array()
	var cap := int(rate * (MAX_LEN + 0.5))
	while pb.is_playing() and frames.size() < cap:
		if job != null and job.cancel: pb.stop(); return null
		var ch := pb.mix_audio(1.0, 2048)
		if ch.is_empty(): break
		frames.append_array(ch)
	pb.stop()
	if frames.is_empty() or frames.size() >= cap: return null
	var mono := true
	for v in frames:
		if absf(v.x - v.y) > 1e-5: mono = false; break
	var pcm := PackedByteArray()
	pcm.resize(frames.size() * (2 if mono else 4))
	var o := 0
	for v in frames:
		pcm.encode_s16(o, int(clampf(v.x, -1.0, 1.0) * 32767.0)); o += 2
		if not mono: pcm.encode_s16(o, int(clampf(v.y, -1.0, 1.0) * 32767.0)); o += 2
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = not mono
	w.data = pcm
	w.resource_name = s.resource_path.get_file()
	return w
