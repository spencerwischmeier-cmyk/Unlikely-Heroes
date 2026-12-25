extends RefCounted
## o1121 (PC only, `--no-o1121` = the old way): the slowest frames of a whole key-pressed game were the ones in which a cutscene sets itself up:
## its script was read and compiled, its music opened, Vesk's acting clips copied and the actors built, all in one frame. The same work, spread:
##   ahead/step   while the picture goes dark (0.7 s) the scene's script and music are read on worker threads, then taken in one a frame
##   MovieSet.step (movie_set.gd)   the opening looks at each of the level's 21,000 pieces, what stays on the set and what goes; in slices, in the dark
##   environment  the level's environment is looked for where it is before a search through the whole level by name (which never found one)
const O838 := preload("res://scripts/level/o838/o838.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1121") and preload("res://scripts/device.gd").tier() == "pc"
const SLICE_US := 6000

var _files: Array = []      # asked for, not collected yet
var _kept: Array = []       # held until the scene has them
var _track := ""
var _clips: Callable       # clips(us) -> true once all are there

func ahead(script: String, track: String, clips: Callable, clip_files: Array) -> void:
	_track = track if Snd.has_music(track) else "cutscene"; _clips = clips
	var music: String = Snd.MUSIC_DIR + _track + ".ogg"
	for p: String in [script, music] + clip_files:
		if p != "" and ResourceLoader.exists(p) and not ResourceLoader.has_cached(p) and O838.ask(p) == OK: _files.append(p)

## one thing a frame, while it gets dark
func step() -> void:
	for p: String in _files:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_take(p)
		return
	if _files.is_empty() and _track != "":
		Snd.ready_track(_track)
		_track = ""
	elif _clips.is_valid():
		if _clips.call(SLICE_US): _clips = Callable()

## dark: whatever is still being read is waited for
func finish() -> void:
	for p: String in _files.duplicate(): _take(p)

func _take(p: String) -> void:
	_files.erase(p)
	_kept.append(ResourceLoader.load_threaded_get(p))

static func environment() -> WorldEnvironment:
	var we: WorldEnvironment = null
	for c in Game.main.get_children(): if c is WorldEnvironment: we = c
	return we
