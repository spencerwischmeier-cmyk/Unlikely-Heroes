extends Node
## uisnd374 (PC): the UI bus and the UI events that had no sound.
##   UI bus   sends to Master, not through SFX: the fight's SFX compressor and dips don't squash a pickup or a menu
##            tick, but it copies the SFX bus's fader and mute every frame, so the EFFECTS slider still sets it; it
##            dips 3 dB under a talking voice (Snd.duck), as SFX dipped it before
##   sliders  a settings slider ticks (ui_move, soft, pitch by the value, 70 ms apart); before, dragging one was silent
##   toasts   a toast card with no sound of its own (none from 100 ms before to 50 ms after) gets the hint-card tick, softly, 2.5 s apart
##   goals    a new objective with no sound of its own gets a soft job_popup, 4 s apart (not in cutscenes)
const U := preload("res://scripts/level/uisnd374/uisnd374.gd")
const DIP := 3.0

var bus := -1
var sliders := {}
var _slider_t := -9.0
var _toast_t := -9.0
var _goal_t := -9.0
var _scan := 0.0
var pending: Array = []     # [due (s), kind, at (s)]
const P420 := preload("res://scripts/level/perf420/perf420.gd")
var _followed := false
var _added: Array = []      # perf420: HSliders added since the last 0.5 s tick

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = AudioServer.get_bus_index("UI")
	if bus < 0:
		AudioServer.add_bus(AudioServer.bus_count); bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "UI"); AudioServer.set_bus_send(bus, "Master")
		var a := AudioEffectAmplify.new(); AudioServer.add_bus_effect(bus, a)
	U.live = self
	if Game.has_signal("objective_set"): Game.objective_set.connect(func(_id, _t): pending.append([_now() + 0.05, "goal", _now()]))

func _exit_tree() -> void:
	if U.live == self: U.live = null
	if get_tree().node_added.is_connected(_on_added): get_tree().node_added.disconnect(_on_added)

func _on_added(n: Node) -> void:
	if n is HSlider: _added.append(n)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _process(dt: float) -> void:
	var sb := AudioServer.get_bus_index("SFX")
	if sb >= 0 and bus >= 0 and bus < AudioServer.bus_count:
		AudioServer.set_bus_volume_db(bus, AudioServer.get_bus_volume_db(sb))
		AudioServer.set_bus_mute(bus, AudioServer.is_bus_mute(sb))
		var a := AudioServer.get_bus_effect(bus, 0) as AudioEffectAmplify
		if a: a.volume_db = -DIP * clampf(float(Snd.duck), 0.0, 1.0)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.5
		if Game.hud and is_instance_valid(Game.hud) and "toast_box" in Game.hud:
			var tb: Node = Game.hud.toast_box
			if not tb.child_entered_tree.is_connected(_toast): tb.child_entered_tree.connect(_toast)
		var found: Array = []
		if not P420.ON or not _followed:      # perf420: one whole-tree search, then the sliders added since (node_added)
			found = get_tree().root.find_children("*", "HSlider", true, false)
			if P420.ON: _followed = true; get_tree().node_added.connect(_on_added)
		else:
			found = _added.filter(func(n): return is_instance_valid(n) and n.is_inside_tree()); _added.clear()
		if preload("res://scripts/level/save397/save397.gd").ON:   # save397: keyed by instance id (never by Object); freed ones dropped
			for id in sliders.keys():
				if typeof(id) != TYPE_INT or not is_instance_id_valid(id): sliders.erase(id)
			for m in found:
				var id: int = m.get_instance_id()
				if not sliders.has(id):
					sliders[id] = true
					(m as HSlider).value_changed.connect(_slid.bind(m))
		else:
			for m in found:
				if not sliders.has(m):
					sliders[m] = true
					(m as HSlider).value_changed.connect(_slid.bind(m))
	var now := _now()
	var i := 0
	while i < pending.size():
		var p: Array = pending[i]
		if now < float(p[0]): i += 1; continue
		pending.remove_at(i)
		# its own sound came with it (100 ms either side): nothing to add
		if U.last_family_t >= float(p[2]) - 0.1: continue
		if p[1] == "toast" and now - _toast_t > 2.5 and not get_tree().paused:
			_toast_t = now; Snd.play("a35_hint_card", -9.0, 0.0, 0.0, 1.12)
		elif p[1] == "goal" and now - _goal_t > 4.0 and not get_tree().paused and not _in_cutscene():
			_goal_t = now; Snd.play("job_popup", -10.0, 0.0, 0.0, 1.06)

## save397: sliders kept by instance id (never reused), and only the ones that exist now. Keyed by the slider
## object, the Dictionary filled with freed sliders at each Quit to Title, and the batcher's walk of it froze the game.
func _hook_sliders() -> void:
	var now := {}
	for m in get_tree().root.find_children("*", "HSlider", true, false):
		var id: int = m.get_instance_id()
		if not sliders.has(id): (m as HSlider).value_changed.connect(_slid.bind(m))
		now[id] = true
	sliders = now

func _in_cutscene() -> bool:
	return Game.get("cutscene_playing") == true or Game.input_locked

func _toast(_c: Node) -> void:
	pending.append([_now() + 0.05, "toast", _now()])

func _slid(v: float, m: HSlider) -> void:
	var now := _now()
	if now - _slider_t < 0.07 or not m.is_visible_in_tree(): return
	_slider_t = now
	var fr := inverse_lerp(m.min_value, m.max_value, v) if m.max_value > m.min_value else 0.5
	Snd.play("ui_move", -12.0, 0.0, 0.0, 0.85 + 0.35 * fr)
