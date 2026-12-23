## pa428: PA announcements fit the moment and never talk over the story (`--no-pa428` = off). Logger: pa428_log.gd.
##
## The level's PAs (report: manager/pa428): the Skyharbor Authority evacuation PA on the docks speakers (panic.gd,
## panic_pa_1..6, subtitled within 60 m, stops for good when the Crane Bot is down), Gizmart's adverts from the plaza
## clock tower (plaza_life.gd), Grudd's yard loudspeaker (yard_life.gd: the cast already waits for him through
## Snd.hold_voice, and end242 switches him off after the boss) and the mast speaker's one "shift two" call (a cast line).
## Found: the docks PA and the plaza adverts check that nobody is talking only when they decide to speak, then play
## 1.6 s later after their chime, and nothing stops them when a cast, Dodger or story line starts during their 5-11 s:
## the courier's job offer ran 7.6 s under the docks PA, Mabbet's camera line 4.8 s under a Gizmart advert. Adverts
## also played in the middle of the plaza fight.
## Fix (existing lines only, nothing new recorded): a docks PA or advert that would start while a cast line plays or
## waits in the queue (or the story holds the floor) does not start; one already running ducks under any cast line
## (-14 dB in 0.25 s, back 0.6 s after it); adverts don't start during a fight. The docks PA's six lines were dealt
## out even on turns where nothing played, so in a roam lines 2, 4 and 6 never came round: a turn with no line keeps it.
extends Node

static var ON: bool = not OS.get_cmdline_user_args().has("--no-pa428")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const DUCK := -14.0
var L: Node
var pas := {}        # name -> { p: AudioStreamPlayer3D, was: bool, base: float, duck: float, quiet_t: float }
var _find_t := 0.0
var stats := { skipped = 0, ducked = 0, fight_skips = 0, line_back = 0 }
var panic: Node = null
var _pa_t := 1e9
var _pa_i := -1
var _try_t := -1.0

static func build(level: Node) -> void:
	if not ON: return
	var me := new(); me.name = "Pa428"; me.L = level
	level.add_child(me)

func _find() -> void:
	for n in L.find_children("*", "Node", true, false):
		var sc: Script = n.get_script()
		if sc == null: continue
		var rp := sc.resource_path
		if rp.ends_with("panic/panic.gd") and not pas.has("docks"): _add("docks", n.get("pa_player")); panic = n
		elif rp.ends_with("plaza/plaza_life.gd") and not pas.has("plaza"): _add("plaza", n.get("_voice"))

func _add(k: String, p) -> void:
	if p is AudioStreamPlayer3D: pas[k] = { p = p, was = false, base = 0.0, duck = 0.0, quiet_t = 0.0 }

static func cast_busy() -> bool:
	if Snd.voice_player != null and Snd.voice_player.playing: return true
	if not Snd.voice_queue.is_empty(): return true
	return float(Snd.get("_hold_until")) > preload("res://scripts/level/f939/f939.gd").menu_sec()

func _process(dt: float) -> void:
	_find_t -= dt
	if _find_t <= 0.0 and pas.size() < 2: _find_t = 1.0; _find()
	var busy := cast_busy()
	_turns()
	for k in pas:
		var e: Dictionary = pas[k]
		var p: AudioStreamPlayer3D = e.p
		if not is_instance_valid(p): continue
		var on := p.playing
		if on and not e.was:
			e.base = p.volume_db; e.duck = 0.0
			if busy:
				p.stop(); on = false; stats.skipped += 1
				if k == "docks": _give_back()
			elif k == "plaza" and V176.fight_on():
				p.stop(); on = false; stats.fight_skips += 1
		elif on:
			# a cast line started under it: duck, and back after
			if busy: e.quiet_t = 0.6
			else: e.quiet_t = maxf(0.0, e.quiet_t - dt)
			var want := DUCK if e.quiet_t > 0.0 else 0.0
			if want < 0.0 and e.duck == 0.0: stats.ducked += 1
			e.duck = move_toward(e.duck, want, dt * absf(DUCK) / (0.25 if want < e.duck else 0.6))
			p.volume_db = e.base + e.duck
		elif e.was:
			if e.duck != 0.0: p.volume_db = e.base
			e.duck = 0.0
		e.was = on

## panic.gd moves on to the next of its six lines whenever it tries to speak, also when the voice budget says no (or
## pa428 holds it back): in a roam lines 2, 4 and 6 were never heard while 1 came round twice. A turn that ends with
## no line keeps its line for next time.
func _turns() -> void:
	if panic == null or not is_instance_valid(panic): return
	var pt: float = float(panic.get("pa_t")); var pi: int = int(panic.get("pa_i"))
	if pt > _pa_t + 5.0 and pt < 1e8: _try_t = 2.2 if pi != _pa_i else -1.0   # a new turn just ran (it took a line if pa_i moved)
	elif _try_t > 0.0:
		_try_t -= get_process_delta_time()
		if pas.has("docks") and (pas.docks.p as AudioStreamPlayer3D).playing: _try_t = -1.0
		elif _try_t <= 0.0: _give_back()
	_pa_t = pt; _pa_i = int(panic.get("pa_i"))

func _give_back() -> void:
	_try_t = -1.0
	if panic and is_instance_valid(panic) and int(panic.get("pa_i")) > 0:
		panic.set("pa_i", int(panic.get("pa_i")) - 1); stats.line_back += 1
	_pa_i = int(panic.get("pa_i")) if panic else -1
