extends "res://scripts/level/pad498/pad498_probe.gd"
## pad500 probe: the 12-22 layers on a pad with synthetic events, on a finished save (roam495_probe.gd `--roam495-make` writes
## one; use a copy). `--auto-continue --no-cutscenes --no-capture --pad-style=ps --save=<copy> --pad500-probe=<parts>
## --rumble424-log=<file>` and its own XDG_DATA_HOME (it rebinds buttons), then quits.
##   runs     a City Run finished twice, a false start, one left half way, and the ring sprint: what the motors do
##   words    Ping and free-roam cards with PING on R1, Cross and the d-pad, both button styles, after a swap and a rebind
##   toggle   FIRE, AIM, WHEEL and JUMP on TOGGLE from pad buttons, as bound and rebound; a mouse bumped while firing
##   glyph    text in the new layers that would turn into a button or key picture by mistake (listed)
const R424 := preload("res://scripts/level/rumble424/rumble424.gd")
const R6 := preload("res://scripts/level/roam496/roam496.gd")
const R5 := preload("res://scripts/level/roam495/roam495.gd")
const Jobs := preload("res://scripts/systems/side_jobs.gd")
const Hold := preload("res://scripts/level/a11y495/a11y495_hold.gd")
const F500 := preload("res://scripts/level/pad500/pad500.gd")
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const FILES := ["level/roam495/roam495", "level/roam496/roam496", "level/open495/open495", "level/jobs251/jobs251", "level/jobs495/jobs495",
	"systems/side_jobs", "systems/dodger_ping", "level/a11y495/a11y495_hold", "level/a11y496/a11y496_texts", "level/hints215/hints215"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 2000
	parts = ["runs", "words", "toggle", "glyph"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad500-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad500] " + s)

## what was sent to the motors since the last call, by FEEL name
var _read := 0
func felt() -> Dictionary:
	var out := {}
	var ls := FileAccess.get_file_as_string(R424._log_path).split("\n", false)
	for i in range(_read, ls.size()):
		var c := ls[i].split("\t")
		if not c[1] in ["out", "drop_under", "drop_gap"]: continue      # (dropped under or right after a landing thump: that is meant)
		for n in F500.FEEL:
			var f: Array = F500.FEEL[n]
			if "%.2f/%.2f/%.2f" % f == "%s/%s/%s" % [c[3], c[4], c[5]]: out[n] = int(out.get(n, 0)) + 1
	_read = ls.size()
	return out

func at(p: Vector3) -> void:      # (off any cable the last spot put him on)
	Game.player.riding = false; Game.player.rail_cool = 0.6
	Game.player.global_position = p; Game.player.velocity = Vector3.ZERO

func until(f: Callable, ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t0 > ms: return false
		await get_tree().physics_frame
	return true

func _start_run(id: String) -> bool:
	var pd: Dictionary = R6.inst.pads[id]; var p: Vector3 = pd.node.global_position
	at(p + Vector3(5, 0.2, 0)); await secs(0.4)
	at(p + Vector3(0, 0.15, 0)); return await until(func(): return not R6.inst.run.is_empty(), 4000)

func _runs() -> void:
	await to(1)
	if not await until(func(): return R6.inst != null and not R6.inst.pads.is_empty(), 60000): check("the pads are there", false); return
	for lap in 2:
		check("lap %d starts" % (lap + 1), await _start_run("plaza")); felt()
		if not await until(func(): return R6.inst.run.get("phase", "go") == "go", 6000) or R6.inst.run.is_empty(): say("  the count ended with Vesk at %s, riding %s, locked %s" % [Game.player.global_position, Game.player.riding, Game.input_locked])
		var n: int = R6.inst.gates.size()
		for i in n:
			await secs(0.7 if lap == 0 else 0.4)
			at(R6.inst.gates[i].pos - Vector3(0, 0.9, 0)); await tick(3)
		await secs(0.4)
		var f := felt()
		check("lap %d: a tick at 2 and 1, GO, each ring but the last, the finish" % (lap + 1), f.get("beep", 0) >= 2 and f.get("go", 0) == 1 and f.get("ring", 0) == n - 1 and f.get(["done", "best"][lap], 0) == 1, "%d rings, felt %s, card %s" % [n, f, R6.inst.card.get("title", "")])
		await secs(1.0)
	await _start_run("plaza"); await until(func(): return R6.inst.run.get("t", 9.0) < 1.2, 4000); felt()     # (leaving sooner is taken as walking past)
	at((R6.inst.pads.plaza.node as Node3D).global_position + Vector3(5, 0.2, 0)); await secs(0.5)
	var a := felt(); check("a false start knocks once", a.get("fail", 0) == 1 and R6.inst.run.is_empty(), str(a))
	await secs(1.0); await _start_run("plaza"); await until(func(): return R6.inst.run.get("phase", "") == "go", 6000); await secs(0.5); felt()
	R6.inst._off("A FIGHT BROKE OUT"); await secs(0.4)
	a = felt(); check("called off by a fight knocks once", a.get("fail", 0) == 1, str(a))
	# the ring sprint (side_jobs.gd)
	var J: Node = Game.main.get_node("SideJobs")
	if not J.pads.has("sprint"): say("no ring sprint in this level"); return
	var sp: Vector3 = J.pads.sprint.pos
	at(sp + Vector3(5, 0.3, 0)); await secs(0.6); at(sp + Vector3(0, 0.2, 0))
	if not await until(func(): return J.run.get("id", "") == "sprint", 5000): check("the ring sprint starts", false); return
	felt(); await until(func(): return J.run.get("phase", "") == "go", 6000)
	var m: int = J.rings.size()
	for i in m: await secs(0.6); at(J.lay.sprint.rings[i].pos - Vector3(0, 0.9, 0)); await tick(3)
	await secs(0.4); a = felt()
	check("ring sprint: the same feel", a.get("go", 0) == 1 and a.get("ring", 0) == m - 1 and a.get("done", 0) + a.get("best", 0) == 1, "%d rings, felt %s" % [m, a])

func _card_text(title: String) -> String:
	for c in Game.hud.toast_box.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("raw") and c.get_meta("raw")[0] == title: return c.get_meta("raw")[1]
	return ""

func _wipe() -> void:
	for c in Game.hud.toast_box.get_children(): Game.hud.toast_box.remove_child(c); c.queue_free()

func _words() -> void:
	await place(); await to(1); M = get_tree().root.find_child("Menus", true, false)
	var pg = get_tree().root.find_child("DodgerPing", true, false)
	Game.hud.h93 = null      # cards come up at once, not queued behind the free-roam talk
	for st in [[1, ["R1", "CROSS", "D-PAD UP"]] if Pad.ps() else [2, ["RB", "A", "D-PAD UP"]]]:     # (--pad-style=ps / xbox)
		for i in 3:
			Pad.reset(); if i > 0: Pad.bind("dodger_ping", ["", "b:0", "b:11"][i])
			_wipe()
			Game.hud.toast("LOST?", P498.words("%s: Dodger Ping shows the way." % pg.key_word(), [pg.key_word]), Color.WHITE, 4.0, "dodger")
			await real(80)
			var s := _card_text("LOST?")
			check("%s pad, PING on %s: LOST? card" % [["PS5", "Xbox"][st[0] - 1], st[1][i]], s.begins_with(st[1][i] + ":"), s)
	Pad.reset()
	if not Pad.ps(): return
	if R5.inst == null or not pg.is_unlocked(): check("free roam with Ping", false, "roam495 %s" % (R5.inst != null)); return
	_wipe(); R5.inst._n = 0; R5.inst._start(); await real(100)
	var c1 := _card_text("THE CITY IS YOURS")
	check("free-roam card on the pad", c1.contains("R1: Ping"), c1)
	Pad.bind("dodger_ping", "b:0"); await real(100)
	var c2 := _card_text("THE CITY IS YOURS"); check("... after a rebind to Cross", c2.contains("CROSS: Ping"), c2)
	await to(0); await real(100)
	var c3 := _card_text("THE CITY IS YOURS"); check("... after a swap to the keys", c3.contains("R: Ping"), c3)
	Pad.reset(); await to(1); _wipe()
	# the GLIDE card the level itself asks for (hints215), with JUMP on HOLD and on TOGGLE
	for v in 2:
		M._set_opt("hold_jump", v)
		var line: String = preload("res://scripts/level/hints215/hints215.gd").glide_line(Game.player)
		check("GLIDE card, JUMP on %s" % ["HOLD", "TOGGLE"][v], line.begins_with("Hold CROSS") if v == 0 else line.contains("Press CROSS again"), line)
	M._set_opt("hold_jump", 0)

func tap(code: String, ms := 60) -> void:
	for on in [true, false]:
		if code.begins_with("a:"):
			for v in ([0.3, 0.7, 1.0] if on else [0.6, 0.2, 0.0]): axis(int(code.substr(2)), v); await real(12)
		else: button(int(code.substr(2)), on)
		await real(ms)

func _toggle() -> void:
	await place(); await to(1); M = get_tree().root.find_child("Menus", true, false)
	for r in Hold.ROWS.values(): M._set_opt(r, 1)
	for b in [["as bound", {}], ["rebound", { fire = "b:10", aim = "b:9", weapon_wheel = "b:7", jump = "b:2" }]]:
		Pad.reset(); for r in b[1]: Pad.bind(r, b[1][r])
		await real(60)
		for a in ["fire", "aim"]:
			var code: String = Pad.code(a)
			await tap(code); await real(250); var on := Input.is_action_pressed(a)
			for i in 30: move(Vector2(3, 1)); await get_tree().process_frame     # the desk is bumped, 0.5 s after the last press
			await real(120); var kept := flags() == [1, 1, 1]
			await to_quiet(); await tap(code)
			check("%s: %s on %s latches, a bumped mouse leaves the pad in hand, a second press lets go" % [b[0], a, Pad.text(a)], on and kept and not Input.is_action_pressed(a), "on %s, kept %s, off %s" % [on, kept, not Input.is_action_pressed(a)])
			await to(1)
		var w: String = Pad.code("weapon_wheel")
		await tap(w); await real(400); var open: bool = Game.combat.wheel_open
		await tap(w); await real(100)
		check("%s: wheel on %s opens and shuts" % [b[0], Pad.text("weapon_wheel")], open and not Game.combat.wheel_open)
		await until(func(): return Game.player.grounded, 3000)
		await tap(Pad.code("jump"), 40); var j := Input.is_action_pressed("jump")
		await until(func(): return Game.player.grounded and not Input.is_action_pressed("jump"), 4000)
		check("%s: jump on %s holds until he lands" % [b[0], Pad.text("jump")], j and not Input.is_action_pressed("jump"))
	Pad.reset()
	for r in Hold.ROWS.values(): M._set_opt(r, 0)

func to_quiet() -> void: await real(450)

func _glyph() -> void:
	var re := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)+)\""); var n := 0
	var seen := {}
	for f in FILES:
		for line in FileAccess.get_file_as_string("res://scripts/%s.gd" % f).split("\n"):
			if line.strip_edges().begins_with("#"): continue
			for m in re.search_all(line):
				var s := m.get_string(1); if s.length() < 4 or not s.contains(" ") or seen.has(s): continue
				seen[s] = true; n += 1
				for d in 2:
					P496.live = true; P496.keys = d == 0; P496._paras.clear()
					if P496._para(Game.hud.body, s, 16) != null: say("picture (%s) in %s: %s" % [["keys", "PS5"][d], f, s])
	say("%d texts looked at" % n)
