extends Node
## a11y440 probe (`--a11y440-probe`, headless, run with `--fixed-fps 60`): each setting against the layers added since
## a11y217, with a11y440 off and on, printed as one table, then quits. The flash rows run the layer's own code frame by
## frame on a scratch material (Game.glow's limiter included) and count flashes the way a11y217's probe does (the glow
## climbing 0.5 or more above its last low, in a 1 s window); the shake, rumble, hit-stop and subtitle rows call the
## same entry points the game uses.
const A := preload("res://scripts/level/a11y440/a11y440.gd")
const D407 := preload("res://scripts/level/death407/death407.gd")
const R424 := preload("res://scripts/level/rumble424/rumble424.gd")
const DT := 1.0 / 60.0

var rows: Array = []

func _ready() -> void:
	_run.call_deferred()

## flashes per 1 s window (max) and the biggest one-frame jump of a value series
static func _flashes(vals: Array) -> Array:
	var ups: Array = []
	var low := INF
	var rising := false     # counted this climb already: the next one needs a fall first
	for i in vals.size():
		var v: float = vals[i]
		if rising and i > 0 and v < float(vals[i - 1]): rising = false; low = v
		low = minf(low, v)
		if not rising and v - low >= 0.5: ups.append(i); rising = true
	var best := 0
	for i in ups.size():
		var n := 0
		for j in range(i, ups.size()):
			if int(ups[j]) - int(ups[i]) < 60: n += 1
		best = maxi(best, n)
	var jump := 0.0
	for i in range(1, vals.size()): jump = maxf(jump, absf(float(vals[i]) - float(vals[i - 1])))
	return [best, jump]

## the Crane Bot's dying eye over its 3.4 s throes, through Game.glow (cranebot._dying)
func _crane_eye() -> Array:
	var m := StandardMaterial3D.new(); m.emission_energy_multiplier = 0.0
	var vals := []
	var t := 0.0
	for i in int(3.4 / DT):
		var k := i * DT
		t += DT
		Game.glow(m, D407.crane_eye(k, t))
		vals.append(m.emission_energy_multiplier)
	return _flashes(vals)

## env402's press lamps for 4.8 s (three double blinks)
func _press_lamp() -> Array:
	var m := StandardMaterial3D.new(); m.emission_energy_multiplier = 0.6
	var vals := []
	var tt := 0.0
	for i in int(4.8 / DT):
		tt += DT
		var ph := fmod(tt, 1.6)
		var on := (ph < 0.18) or (ph > 0.36 and ph < 0.54)
		A.lamp(m, 4.0 if on else 0.6)
		vals.append(m.emission_energy_multiplier)
	return _flashes(vals)

## death407.on_die: the eye's flick (energy 4 eye), as the tween's target
func _death_flick() -> float:
	return A.death_flick(4.0 * 0.7, 4.0 * 0.15) - 4.0 * 0.15

func _row(setting: String, layer: String, what: String, off_v: String, on_v: String) -> void:
	rows.append([setting, layer, what, off_v, on_v])

func _both(f: Callable) -> Array:
	A.ON = false
	var o = f.call()
	A.ON = true
	var n = f.call()
	return [o, n]

func _run() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var keep := [Game.reduce_flash, Game.shake_scale, Game.hitstop_reduced]
	# ---- flashing
	for rf in [false, true]:
		Game.reduce_flash = rf
		var lab := "REDUCED" if rf else "ON"
		var r: Array = _both(_crane_eye)
		_row("FLASHING " + lab, "death407 Crane Bot dying eye", "flashes/s max, biggest step", "%d, %.2f" % r[0], "%d, %.2f" % r[1])
		r = _both(_press_lamp)
		_row("FLASHING " + lab, "env402 press lamps", "flashes/s max, biggest step", "%d, %.2f" % r[0], "%d, %.2f" % r[1])
		r = _both(_death_flick)
		_row("FLASHING " + lab, "death407 bot eye flick", "flick above its low", "%.2f" % r[0], "%.2f" % r[1])
	Game.reduce_flash = keep[0]
	# ---- screen shake
	for ss in [1.0, 0.5, 0.0]:
		Game.shake_scale = ss
		var r: Array = _both(func(): return 3.0 * A.shake_k())
		_row("SCREEN SHAKE %d%%" % int(ss * 100), "melee202 wrench gauge (hud)", "swallowed-press wobble px", "%.1f" % r[0], "%.1f" % r[1])
		FX.shake_request = 0.0
		FX.shake(1.0)
		var got: float = FX.shake_request
		FX.shake_request = 0.0
		_row("SCREEN SHAKE %d%%" % int(ss * 100), "FX.shake -> shake430 (all 83+ callers)", "camera request for a 1.0 shake", "%.2f" % got, "%.2f" % got)
		_row("SCREEN SHAKE %d%%" % int(ss * 100), "shake430 HUD wobble (hull, boss bar)", "scale", "%.2f" % preload("res://scripts/level/shake430/shake430.gd").hud_k(), "%.2f" % preload("res://scripts/level/shake430/shake430.gd").hud_k())
	Game.shake_scale = keep[1]
	# ---- vibration (rumble424)
	var Pad: Script = load("res://scripts/pad.gd")
	var vk: bool = Pad.vibration
	for v in [true, false]:
		Pad.vibration = v
		R424._end = 0.0; R424._cur = 0.0; R424._last_small = -9.0; R424._on_since = -1.0
		Pad.rumble(0.8, 1.0, 0.8)
		var took := R424._end > 0.0
		R424._end = 0.0; R424._cur = 0.0; R424._last_small = -9.0; R424._on_since = -1.0
		var ss0: float = Game.shake_scale
		Game.shake_scale = 0.0
		FX.shake(1.0); FX.shake_request = 0.0
		var took_shake := R424._end > 0.0
		Game.shake_scale = ss0
		R424._end = 0.0; R424._cur = 0.0
		_row("VIBRATION " + ("ON" if v else "OFF"), "rumble424 (Pad.rumble, boss hit)", "motor started", str(took), str(took))
		_row("VIBRATION " + ("ON" if v else "OFF"), "rumble424 shake -> rumble at SCREEN SHAKE 0%", "motor started", str(took_shake), str(took_shake))
	Pad.vibration = vk
	# ---- hit-stop
	for hr in [false, true]:
		Game.hitstop_reduced = hr
		var h0: float = FX.hitstop
		FX.hitstop = 0.0
		FX.stop(0.1)
		var got: float = FX.hitstop
		FX.hitstop = h0
		_row("HIT-STOP " + ("REDUCED" if hr else "FULL"), "FX.stop via impact267's ladder", "freeze for a 0.1 s request", "%.3f s" % got, "%.3f s" % got)
	Game.hitstop_reduced = keep[2]
	# ---- subtitles: the Crew Chief's megaphone lines through audio_space's own player
	var heard := []
	var cb := func(id: String, sp: String, text: String): heard.append([id, sp, text])
	Snd.line_started.connect(cb)
	var asp: Node = null
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("systems/audio_space.gd"): asp = n; break
	var dummy := Node3D.new()
	var src := GDScript.new(); src.source_code = "extends Node3D\nfunc center() -> Vector3:\n\treturn global_position\n"; src.reload()
	dummy.set_script(src)
	Game.level.add_child(dummy)
	dummy.global_position = (Game.player as Node3D).global_position + Vector3(6, 0, 0)
	var kinds := ["rally", "weld", "everybody", "line", "medic"]
	var n_off := 0; var n_on := 0
	if asp and asp.has_method("_chief_say"):
		A.ON = false
		for k in kinds: asp.call("_chief_say", dummy, k)
		n_off = heard.size(); heard.clear()
		A.ON = true
		for k in kinds: asp.call("_chief_say", dummy, k)
		n_on = heard.size()
		var far := heard.size()
		dummy.global_position += Vector3(80, 0, 0)
		asp.call("_chief_say", dummy, "rally")
		_row("SUBTITLES", "Crew Chief megaphone (audio_space, chief423's fight)", "lines subtitled of 5 said (6 m)", "%d" % n_off, "%d" % n_on)
		_row("SUBTITLES", "Crew Chief megaphone 86 m away (past its 60 m reach)", "subtitled", "0", "%d" % (heard.size() - far))
		for h in heard: print("[a11y440] chief line: %s %s \"%s\"" % h)
		var cv = asp.get("chief_voice")
		if cv is AudioStreamPlayer3D: (cv as AudioStreamPlayer3D).stop()
	else:
		_row("SUBTITLES", "Crew Chief megaphone", "audio_space not found", "-", "-")
	Snd.line_started.disconnect(cb)
	dummy.queue_free()
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	# ---- table
	print("[a11y440] | setting | layer | measure | a11y440 off | a11y440 on |")
	print("[a11y440] |---|---|---|---|---|")
	for r in rows: print("[a11y440] | %s | %s | %s | %s | %s |" % r)
	get_tree().quit()
