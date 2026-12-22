extends "res://scripts/level/pad497/pad497_probe.gd"
## pad498 probe: swapping between pad and keyboard / mouse with synthetic events. `--pad498-probe=<parts>` (comma list,
## default all; run with --no-title --no-bots --no-cutscenes --no-capture --pad-style=ps --save=<own> and its own
## XDG_DATA_HOME, it rebinds keys), then quits.
##   swap   the first press, push, click or mouse move after a rest: do all three "in hand" flags follow, and at once
##   both   both used together for 2 s, a key let go after the swap, a trembling worn stick: how often the prompts flip
##   words  objective, banner, cards showing / waiting: after a swap and after a rebind they must read as fresh ones do
##   menus  pause, settings, moves, progress and shop hints after a swap, and the scroll position
const Pad := preload("res://scripts/pad.gd")
const P498 := preload("res://scripts/level/pad498/pad498.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const T27 := preload("res://scripts/systems/teach27.gd")
const O := preload("res://scripts/level/open237/open237.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 2000
	parts = ["swap", "both", "words", "menus"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad498-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad498] " + s)
func flags() -> Array: return [int(Game.player.using_pad), int(Pad.using), int(M.ui_dev)]
func k(c: Key, on := true, echo := false) -> void:
	var e := InputEventKey.new(); e.physical_keycode = c; e.keycode = c; e.pressed = on; e.echo = echo; Input.parse_input_event(e)
func move(v: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.relative = v; e.position = Vector2(300, 300); Input.parse_input_event(e)
func click(on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = on; e.position = Vector2(300, 300); Input.parse_input_event(e)
func to(d: int) -> void:
	await real(500)
	if d == 1: button(JOY_BUTTON_DPAD_DOWN, true); await real(40); button(JOY_BUTTON_DPAD_DOWN, false)
	else: k(KEY_F13); await real(40); k(KEY_F13, false)
	await real(40)

func _swap() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false)
	var ways := [["key", 0, func(): k(KEY_F13), func(): k(KEY_F13, false)], ["click", 0, func(): click(true), func(): click(false)],
		["mouse move", 0, func(): move(Vector2(9, 0)), func(): pass],
		["pad button", 1, func(): button(JOY_BUTTON_DPAD_DOWN, true), func(): button(JOY_BUTTON_DPAD_DOWN, false)],
		["stick push 0.4", 1, func(): axis(0, 0.4), func(): axis(0, 0.0)], ["trigger", 1, func(): axis(5, 0.9), func(): axis(5, 0.0)]]
	for paused in [false, true]:
		if paused: M.open_pause(); await real(500)
		for w in ways:
			await to(1 - w[1])
			await real(500)
			w[2].call()
			var n := 0
			while flags() != [w[1], w[1], w[1]] and n < 30: await get_tree().process_frame; n += 1
			check("%s after the other device%s" % [w[0], ", paused" if paused else ""], n <= 2, "all three right after %s frames, flags %s" % [n if n < 30 else "30+", flags()])
			w[3].call(); await real(60)
		if paused: M.close_pause(); await real(300)
	# a new hero (a level load) while the pad is in hand
	await to(1)
	Game.player.using_pad = false
	var nd = get_parent().get_node_or_null("Pad498")
	if nd: nd._who = 0
	await real(100)
	check("a fresh level keeps the pad in hand", Game.player.using_pad)

func _flips(ms: int, act: Callable) -> int:
	var t0 := Time.get_ticks_msec(); var n := 0; var last := flags(); var i := 0
	while Time.get_ticks_msec() - t0 < ms:
		act.call(i); i += 1
		await get_tree().process_frame
		var f := flags()
		if f != last: n += 1; last = f
	return n

func _both() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false)
	for c in 4:
		var d: int = c % 2; var j: int = c / 2
		await to(d); await real(500)
		var gap: int = [160, 520][j]; var st := [-1, -1]
		var n: int = await _flips(2500, func(i):
			axis(0, 0.7 + 0.25 * sin(i * 0.9)); move(Vector2(8, 3))
			var t := Time.get_ticks_msec()
			if t / (gap / 2) != st[0]: st[0] = t / (gap / 2); k(KEY_F13, st[0] % 2 == 0)
			if (t + 60) / (gap / 2 + 25) != st[1]: st[1] = (t + 60) / (gap / 2 + 25); button(JOY_BUTTON_DPAD_DOWN, st[1] % 2 == 0))
		axis(0, 0.0); k(KEY_F13, false); button(JOY_BUTTON_DPAD_DOWN, false); await real(100)
		check("both used for 2.5 s, starting on %s, a press every %.2f s" % [["keys", "pad"][d], gap / 1000.0], n <= 1, "%d flips" % n)
	await to(0); k(KEY_F13); await real(600)
	button(JOY_BUTTON_DPAD_DOWN, true); await real(60); k(KEY_F13, false); await real(60)
	check("a key let go after the pad took over", flags() == [1, 1, 1], str(flags()))
	button(JOY_BUTTON_DPAD_DOWN, false); await real(500)
	button(JOY_BUTTON_DPAD_DOWN, true); await real(50); k(KEY_F13); await real(40)
	check("a key pressed 50 ms after a pad button takes over at once", flags() == [0, 0, 0], str(flags()))
	k(KEY_F13, false); button(JOY_BUTTON_DPAD_DOWN, false); await to(0)
	var m: int = await _flips(2000, func(i):
		axis(2, 0.31 + 0.04 * sin(i * 1.7))
		if i % 40 == 0: move(Vector2(8, 0)))
	axis(2, 0.0); await real(60)
	check("a worn stick trembling at 0.31 while on the mouse", m <= 1 and flags() == [0, 0, 0], "%d flips, ends on %s" % [m, flags()])
	await to(0); await real(500)
	k(KEY_F13); await real(100); button(JOY_BUTTON_DPAD_DOWN, true); await real(40); button(JOY_BUTTON_DPAD_DOWN, false); await real(600)
	check("one pad press 0.1 s after a key still takes over once the keys rest", flags() == [1, 1, 1], str(flags()))
	k(KEY_F13, false); await real(60)

# what is asked for: [name, how it is asked for]. Asked again on the other device it must give the words on screen.
func _asks() -> Array:
	var p = Game.player
	var hot := { kb = "Shoot the hornet down (click to fire)", pad = "Shoot the hornet down ({fire} to fire)", touch = "" }
	var fuse := { kb = "Step out of the ring, or swing first (F): the wrench sends it back at its friends.", pad = "Step out of the ring, or swing first ({melee}): the wrench sends it back at its friends.", touch = "" }
	var bl := { kb = "Click to fire your blaster. It locks onto the bot nearest the crosshair.", pad = "Pull {fire} to fire your blaster. It locks onto the bot nearest the crosshair.", touch = "" }
	var pg = get_tree().root.find_child("DodgerPing", true, false)
	var out := [["objective: first steps", "obj", func(): return "Find Dodger on top of the scrap pile (WASD to run, Space to jump)"],
		["objective: wrench", "obj", func(): return "Whack the bots with your wrench (F to swing)"],
		["objective: hornet", "obj", func(): return HintDev.pick(hot)],
		["banner: wrench", "ban", func(): return "Whack the bots with your wrench (F to swing)"],
		["card: red ring", "card", func(): return HintDev.pick(fuse)], ["card: blaster", "card", func(): return HintDev.pick(bl)]]
	for m in [["double jump", "Press %s again in the air.", ["jump"]], ["slide", "Hold %s after a dash to slide. Press %s mid-slide to jump out.", ["dash", "jump"]], ["vault", "Dash into a crate to vault it (%s).", ["dash"]]]:
		out.append(["card: " + m[0], "hint", func(): return m[1] % m[2].map(func(a): return p._btn(a))])
	out.append(["card: rail hop", "hint", func(): return preload("res://scripts/level/hints215/hints215.gd").rail_hop(p, "")])
	for w in ["hive_plate", "hive_close", "group", "quench", "glint"]: out.append(["teach27: " + w, "t27", w])
	if pg: out.append(["card: ping", "ping", pg])
	return out

func _card_now() -> String:
	for c in Game.hud.toast_box.get_children(): if not c.is_queued_for_deletion() and str(c.get_meta("d").sub) != "": return c.get_meta("d").sub
	return ""

func _clear() -> void:
	for c in Game.hud.toast_box.get_children(): Game.hud.toast_box.remove_child(c); c.queue_free()
	if Game.hud.h93: Game.hud.h93.queue.clear()
	Teach.inst.queue.clear(); Teach.inst.on_until = -1000.0

## put it on screen (or ask for it and leave it waiting) the way the game does; "" = nothing came up
func _show(a: Array, wait: bool) -> void:
	_clear()
	match a[1]:
		"obj": Game.objective_set.emit("junkyard", a[2].call())
		"ban": Game.hud.show_banner("NEW", a[2].call())
		"card": Game.hud.toast("CARD", a[2].call(), Color.WHITE, 6.0)
		"hint": Teach.inst.queue.clear(); Game.data.collected.erase("hint:p498"); Game.player._hint("p498", "MOVE", a[2].call())
		"t27":
			Game.data.collected.erase("hint:t27_" + a[2]); T27.inst.pending_until = -1.0; T27.inst.last_card = -1000.0; T27.inst._card(a[2])
		"ping": a[2]._tutorial_show()
	if wait: return
	_push()
func _push() -> void:
	for q in Teach.inst.queue.duplicate(): q.fn.call()
	Teach.inst.queue.clear()
	var h = Game.hud.h93
	if h: for q in h.queue.duplicate(): Game.hud.toast_now(q.title, q.sub, q.color, 6.0, q.icon)
	if h: h.queue.clear()
func _reads(a: Array) -> String:
	match a[1]:
		"obj": return Game.hud.obj_text
		"ban": return Game.hud.banner_sub
	return _card_now()

func _words() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false)
	Game.unlock("thump_lobber"); Game.unlock("seeker_hive"); Game.unlock("scatter_bloom")
	Teach.inst.set_process(false); if Game.hud.h93: Game.hud.h93.set_process(false)
	var rebind := func(on: bool):
		PCS.reset_keys()
		if on: for r in [["melee", KEY_G], ["jump", KEY_J], ["dash", KEY_K], ["fire", KEY_L], ["weapon_3", KEY_8], ["dodger_ping", KEY_P], ["move_left", KEY_U]]: PCS.bind(r[0], 0, code(r[1]))
	var bad := {}
	for a in _asks():
		# what it should read: asked for fresh on each device, and on the keys after the rebind
		await to(0); _show(a, false); var kb := _reads(a)
		rebind.call(true); await real(60); _show(a, false); var re := _reads(a); rebind.call(false); await real(60)
		await to(1); _show(a, false); var pd := _reads(a)
		var res := []
		var cmp := func(what: String, want: String):
			var got := _reads(a)
			if got != want: res.append("%s reads '%s'" % [what, got])
		if kb == "" or kb == pd: res.append("nothing to compare: '%s' / '%s'" % [kb, pd])
		if re == kb: res.append("the rebind changes nothing: '%s'" % re)
		await to(0); _show(a, false); await to(1); cmp.call("keys to pad", pd)
		for c in Game.hud.toast_box.get_children():
			var d: Dictionary = c.get_meta("d")
			if absf(c.custom_minimum_size.y - Game.hud.toast_h(d.sub)) > 0.5: res.append("card %.0f px high, needs %.0f" % [c.custom_minimum_size.y, Game.hud.toast_h(d.sub)])
			var P6 := preload("res://scripts/level/pad496/pad496.gd"); var f: Font = Game.hud.body
			if P6.height(f, d.sub, 17, P6.even(f, d.sub, 326.0, 17)) > P6.height(f, d.sub, 17, 326.0) + 0.5: res.append("the text runs past the card")
		await to(0); cmp.call("and back", kb)
		rebind.call(true); await real(60); cmp.call("rebind", re); rebind.call(false); await real(60)
		if a[1] in ["card", "hint", "t27"]:
			_show(a, true); await to(1); _push(); cmp.call("waited over a swap", pd)
		check(a[0], res.is_empty(), "'%s' | '%s' | '%s'  %s" % [kb, pd, re, "; ".join(res)])
	# the objective's chip must not open again for a swap
	await to(0); Game.objective_set.emit("junkyard", "Whack the bots (F to swing)"); Game.hud.obj_t = 20.0; await to(1)
	check("a swap doesn't open the objective again", Game.hud.obj_t > 19.0, "%.1f" % Game.hud.obj_t)
	_clear()

func _hints_all(n: Node) -> String:
	var s := ""
	for l in n.find_children("*", "Label", true, false): if (l as Label).is_visible_in_tree(): s += l.text + " | "
	return s

func _menus() -> void:
	await place(); M = get_tree().root.find_child("Menus", true, false)
	var pages := { "pause": [], "settings": ["_open_settings"], "moves": ["_open_moves"], "progress": ["_open_progress"] }
	for pg in pages:
		await to(0); M.open_pause(); await real(300)
		for f in pages[pg]:
			if M.has_method(f): M.call(f)
			else: say("no %s" % f)
		await real(400)
		var a := _hints_all(M)
		var sc: ScrollContainer = M.moves_scroll if pg == "moves" else (M.progress_scroll if pg == "progress" else null)
		if sc: sc.scroll_vertical = 300; await real(80)
		var s0: int = sc.scroll_vertical if sc else 0
		axis(0, 0.4); await real(120); axis(0, 0.0)
		var b := _hints_all(M)
		if pg != "pause": check("%s: hints follow a light stick push" % pg, a != b and not b.contains("Esc"), "'%s'" % b.right(130))
		if sc: check("%s: stays where it was scrolled to" % pg, sc.scroll_vertical == s0 and (s0 > 0 or pg == "progress"), "%d -> %d" % [s0, sc.scroll_vertical])
		var guard := 0
		while M.state != "" and guard < 5: await key(KEY_ESCAPE); await real(200); guard += 1
	var g = _g(); Game.data["nuts"] = 99999
	await to(0); g._open(0); await real(450); await key(KEY_DOWN); await key(KEY_UP)
	for r in g.rows: if r.id == "bench": r.button.grab_focus()
	await real(60)
	var w0: String = g.info_text
	await to(1)
	# to() steps a row with the d-pad: go by the words
	check("shop: the line under the rows", not g.info_text.contains("SPACE"), "'%s' -> '%s'" % [w0, g.info_text])
	for r in g.rows: if r.id == "bench": r.button.grab_focus()
	await real(500); move(Vector2(9, 0)); await real(60)
	check("shop: and back on a mouse move", g.info_text.contains("SPACE"), "'%s'" % g.info_text)
	await key(KEY_ESCAPE)
