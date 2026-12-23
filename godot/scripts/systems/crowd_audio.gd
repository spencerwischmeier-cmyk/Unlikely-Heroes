extends Node
## Crowd audio (2026-11-28), on top of the citizens in scripts/level/panic/crowd.gd:
## - Walla that follows the crowd: a loop of indistinct frightened chatter (sfx/crowd_walla_panic) placed at
##   the centre of the people near Vesk and as loud as there are many of them, so a packed plaza or a
##   shuttle queue swells and an empty deck goes quiet. Once the Crane Bot is down (crowd.calm) it crossfades
##   to relieved chatter and scattered cheers (sfx/crowd_walla_cheer). `--no-crowd-walla`.
## - Reactions, short and mostly wordless, from the person they belong to (same four citizen voices as
##   their panic barks, art/voice_crowd_react.py -> audio/voice/panic_<who>_<gasp|whoa|cheer>_<n>):
##   a gasp when a bot blows up near someone, a "whoa!" when Vesk zooms past at speed, and a few cheers
##   (with a wave or a hop) from the people around when he clears a fight nearby (the FIGHT CLEAR stamp).
##   `--no-crowd-react`.
## `--crowd-audio-debug` prints the walla level and each reaction.

const R := 20.0               # people this close to Vesk count toward the walla
const BARK := {"cit_frog": "frog", "cit_bird": "bird", "cit_mole": "mole", "cit_goat": "goat"}

var walla_on := true
var react_on := true
var debug := false
var crowd: Node = null
var find_t := 0.0
var tick := 0.0
var walla := {}               # "panic" / "cheer" -> AudioStreamPlayer3D
var walla_lin := 0.0
var want_lin := 0.0
var centre := Vector3.ZERO
var want_centre := Vector3.ZERO
var calm_k := 0.0
var lib_k := 0.0             # share of the people near Vesk whose area he has liberated (systems/liberation.gd): they sound relieved too
var players: Array[AudioStreamPlayer3D] = []
var cd := {"gasp": 0.0, "whoa": 0.0, "cheer": 0.0}
var last_stamp := 0.0
var dbg_t := 2.0
var clear_t := 0.0
var _misses := 0
## web/phone: the walla measure runs at 2 Hz instead of 4 (`--no-lite-extra`: 4 Hz everywhere)
var LITE: bool = preload("res://scripts/device.gd").lite() and not OS.get_cmdline_user_args().has("--no-lite-extra")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	walla_on = not args.has("--no-crowd-walla")
	react_on = not args.has("--no-crowd-react")
	debug = args.has("--crowd-audio-debug")
	if react_on:
		Game.bot_killed.connect(_on_bot_killed)
		for i in 3:
			var p := AudioStreamPlayer3D.new(); p.bus = "World"; p.unit_size = 6.0; p.max_distance = 40.0
			p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			add_child(p); players.append(p)

func _find_crowd() -> void:
	find_t -= get_process_delta_time()
	if find_t > 0.0 or Game.level == null or not is_instance_valid(Game.level): return
	find_t = minf(2.0 + _misses * 2.0, 10.0); _misses += 1   # back off: a recursive find over the whole level
	var pn: Node = preload("res://scripts/level/o1051/o1051.gd").named(Game.level, "Crowd")      # o1051
	if pn and pn.get("people") != null: crowd = pn; _misses = 0

func _people() -> Array:
	return crowd.people if crowd and is_instance_valid(crowd) and crowd.get("people") != null else []

func _process(dt: float) -> void:
	if crowd == null or not is_instance_valid(crowd): _find_crowd()
	if crowd == null or Game.player == null or not is_instance_valid(Game.player): _fade(dt); return
	var pp: Vector3 = Game.player.global_position
	tick -= dt
	if tick <= 0.0:
		tick = 0.5 if LITE else 0.25
		_measure(pp)
	for k in cd: cd[k] -= dt
	clear_t -= dt
	if walla_on: _update_walla(dt)
	if react_on:
		_check_whoa(pp)
		if clear_t <= 0.0: clear_t = 0.2; _check_clear(pp)   # the stamp check looks a node up: a few times a second is plenty
	if debug:
		dbg_t -= dt
		if dbg_t <= 0.0:
			dbg_t = 2.0
			print("[crowd-audio] walla=%.2f want=%.2f calm=%.2f people=%d" % [walla_lin, want_lin, calm_k, _people().size()])

# ------------------------------------------------------------------ walla
func _measure(pp: Vector3) -> void:
	var w := 0.0; var c := Vector3.ZERO; var wl := 0.0
	for p in _people():
		if not p.active or p.state == "gone": continue
		var d: float = (p.pos as Vector3).distance_to(pp)
		if d > R: continue
		var k := 1.0 - d / R
		w += k; c += (p.pos as Vector3) * k
		if p.get("lib", false): wl += k
	want_lin = clampf(w / 6.0, 0.0, 1.0)
	if Game.input_locked: want_lin *= 0.5
	lib_k = wl / w if w > 0.01 else lib_k
	if w > 0.01: want_centre = c / w
	elif centre == Vector3.ZERO: want_centre = pp

func _walla_player(n: String) -> AudioStreamPlayer3D:
	if walla.has(n): return walla[n]
	if not Snd.streams.has(n): return null
	var s: AudioStream = Snd.stream(n).duplicate()
	if "loop" in s: s.loop = true
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "Amb"; p.unit_size = 12.0; p.max_distance = 70.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.volume_db = -60.0
	add_child(p); walla[n] = p
	return p

func _update_walla(dt: float) -> void:
	walla_lin = move_toward(walla_lin, want_lin, dt * 0.5)
	centre = want_centre if centre == Vector3.ZERO else centre.lerp(want_centre, 1.0 - exp(-1.5 * dt))
	calm_k = move_toward(calm_k, 1.0 if crowd.get("calm") == true else lib_k, dt * 0.2)
	for n in ["crowd_walla_panic", "crowd_walla_cheer"]:
		var k := walla_lin * (calm_k if n == "crowd_walla_cheer" else 1.0 - calm_k)
		var p := _walla_player(n)
		if p == null: continue
		if k > 0.01:
			if not preload("res://scripts/level/o737/o737.gd").on(p): p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0))
			p.global_position = centre + Vector3(0, 1.4, 0)
			p.volume_db = -3.0 + linear_to_db(k)
		elif preload("res://scripts/level/o737/o737.gd").on(p): p.stop()     # o737

func _fade(dt: float) -> void:
	walla_lin = move_toward(walla_lin, 0.0, dt * 0.5)
	for n in walla:
		var p: AudioStreamPlayer3D = walla[n]
		if walla_lin <= 0.01 and preload("res://scripts/level/o737/o737.gd").on(p): p.stop()

# ------------------------------------------------------------------ reactions
func _near(at: Vector3, r: float, skip := []) -> Dictionary:
	var best := {}; var bd := r
	for p in _people():
		if not p.active or p.state == "gone" or skip.has(p): continue
		var d: float = (p.pos as Vector3).distance_to(at)
		if d < bd: bd = d; best = p
	return best

func _busy() -> bool:
	var bp = crowd.get("bark_player") if crowd else null
	return bp != null and (bp as AudioStreamPlayer3D).playing

func _react(p: Dictionary, kind: String, db := 0.0, anim := "") -> bool:
	var who: String = BARK.get(p.species, "")
	var ids := []
	for i in range(1, 6):
		var id := "panic_%s_%s_%d" % [who, kind, i]
		if ResourceLoader.exists("res://audio/voice/%s.ogg" % id): ids.append(id)
	if ids.is_empty(): return false
	var pl: AudioStreamPlayer3D = null
	for x in players: if not x.playing: pl = x; break
	if pl == null or not preload("res://scripts/level/voice176/voice176.gd").world_ok("citizen", 2.0): return false
	var said: String = preload("res://scripts/level/l978/l978.gd").other(ids, ids.pick_random())     # l978: in free roam not the same exclamation again
	pl.stream = load("res://audio/voice/%s.ogg" % said)
	pl.pitch_scale = randf_range(0.97, 1.05); pl.volume_db = db + preload("res://scripts/level/vo282/vo282.gd").of(pl.stream)   # vo282
	pl.global_position = (p.pos as Vector3) + Vector3(0, 1.5, 0)
	pl.play(); preload("res://scripts/level/l978/l978.gd").spoke(pl, said)
	preload("res://scripts/level/a11y500/a11y500.gd").react(pl, pl.stream.resource_path.get_file().get_basename(), db)   # a11y500: its words
	preload("res://scripts/level/vidle441/vidle441.gd").noticed(pl.global_position)   # vidle441: Vesk glances at a citizen calling out
	if anim != "" and p.state == "react" and crowd.has_method("_play"): crowd._play(p, anim)
	if debug: print("[crowd-audio] %s from %s" % [kind, who])
	return true

func _on_bot_killed(_bot: Node, pos: Vector3, _kind: String) -> void:
	if cd.gasp > 0.0 or crowd == null or Game.input_locked or _busy(): return
	if Game.player and pos.distance_to(Game.player.global_position) > 30.0: return
	var p := _near(pos, 12.0)
	if p.is_empty() or randf() > 0.5: return
	if _react(p, "gasp", -2.0): cd.gasp = randf_range(3.5, 6.0)

func _check_whoa(pp: Vector3) -> void:
	if cd.whoa > 0.0 or Game.input_locked: return
	var v: Vector3 = Game.player.velocity
	if Vector2(v.x, v.z).length() < 13.0 and v.length() < 15.0: return
	var p := _near(pp, 7.0)
	if p.is_empty() or _busy(): cd.whoa = 0.3; return   # nobody near: look again in a moment, not every frame
	cd.whoa = 4.0
	if randf() > 0.6: return
	if _react(p, "whoa", -1.0, "wave"): cd.whoa = randf_range(9.0, 14.0)

## the FIGHT CLEAR stamp (systems/fight_reward.gd) just went up: the people around cheer
func _check_clear(pp: Vector3) -> void:
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	if fr == null or fr.get("stamp_t") == null: return
	var st: float = fr.stamp_t
	var rose := st > last_stamp + 0.5
	last_stamp = st
	if not rose or cd.cheer > 0.0: return
	cd.cheer = 8.0
	var used := []
	for i in 3:
		var p := _near(pp, 30.0, used)
		if p.is_empty(): break
		used.append(p)
		get_tree().create_timer(0.35 + i * 0.55, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_react.bind(p, "cheer", -1.0 - i * 2.0, "hop" if i % 2 else "wave"))
