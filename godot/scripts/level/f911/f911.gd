extends RefCounted
## f911 (`--no-f911` = off): a zone's own line asked for during a cutscene is said 0.6 s after it (lines210). It waited in memory only:
## with the game closed then, or while the line was being said, nobody ever heard the rest of it. It now stays in the save
## (data.f911_due) until it has been said to the end, and lines210 says it after Continue, still only in the same zone.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f911")
const KEY := "f911_due"
const GIVE_UP := 20.0          # s: a line that never got its turn is let go
static var _wait := {}         # id -> [zone index, seconds waited, started]
static var _on_air := ""

## lines210.blocked: `list` is what waits for the end of the scene
static func waiting(list: Array) -> void:
	if ON: Game.data[KEY] = list.duplicate(true); Game.save()

## lines210._ready: a new level starts with nothing left over from the one before the quit
static func fresh(list: Array) -> void:
	_wait.clear(); _on_air = ""
	if ON: list.clear()

## lines210._after_cut: what is due now, the save's own list after a Continue
static func due(list: Array) -> Array:
	if not ON: return list
	var d = Game.data.get(KEY)
	return (d as Array).duplicate(true) if d is Array else list

## ... a line of it was asked for (`said`), or belongs to a zone that is over
static func asked(d: Array, said: bool) -> void:
	if not ON: return
	if said: _wait[str(d[0])] = [int(d[1]), 0.0, false]
	else: _drop(str(d[0]))

static func started(id: String) -> void:
	_on_air = id
	if _wait.has(id): _wait[id][2] = true

static func tick(dt: float) -> void:
	if _wait.is_empty() or (Engine.get_main_loop() as SceneTree).paused: return     # (paused, the voice counts as silent)
	var talking: bool = Snd.voice_player != null and Snd.voice_player.playing
	for id: String in _wait.keys():
		var w: Array = _wait[id]
		w[1] += dt
		if (w[2] and not (talking and _on_air == id)) or (w[1] > GIVE_UP and not w[2]): _wait.erase(id); _drop(id)

static func _drop(id: String) -> void:
	var d = Game.data.get(KEY)
	if not (d is Array): return
	var left := (d as Array).filter(func(e): return e is Array and str(e[0]) != id)
	if left.is_empty(): Game.data.erase(KEY)
	else: Game.data[KEY] = left
	Game.save()

## save207.mend: a save just read
static func mend(d: Dictionary) -> void:
	if not d.has(KEY): return
	var v = d[KEY]
	var ok: bool = ON and v is Array
	if ok:
		for e in v: if not (e is Array and e.size() == 2 and e[0] is String and (e[1] is int or e[1] is float)): ok = false
	if not ok: d.erase(KEY)
