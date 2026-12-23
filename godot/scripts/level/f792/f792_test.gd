extends "res://scripts/level/save207/save207_test.gd"
## f792 (`--f792-test[=case,case]`, with --no-capture --no-cutscenes --save=<name>; NOT --no-title): what Vesk bought at Gizmart is the same after every
## way of leaving. The shelf is bought empty through the shop's own buy path, then everything owned, both wallets, ammo, weapon levels and each
## stat the parts move are compared with how they were:
##   all      Normal: buy everything and a path on each bench, leave the shop, open it again, be knocked out, Quit to Title + Continue
##   again    (after all) the same save twice more: the game closed, then Quit to Title
##   newgame  (after again) New Game over that save: nothing is left of it
##   relaxed / spicy   the same on the other two difficulties, one Continue
##   hard     one thing bought and the game closed at once: it is owned and paid for, once
##   level    a weapon levels up and the game closes at once: the level is kept
##   bench    a save from the old flat bench (parts on two paths): Continue keeps the dearer path and pays the other back
##   fight    something bought in the middle of a fight, soft quit: owned, and the wallet never goes under zero
const Tune := preload("res://scripts/systems/tuneup.gd")
const Upg := preload("res://scripts/systems/upgrades.gd")
const Fund := preload("res://scripts/systems/fixit_fund.gd")
const WK := preload("res://scripts/player/wrench_kit.gd")
const PATHS := { "arc_lancer": 1, "scatter_bloom": 2, "thump_lobber": 3, "seeker_hive": 2 }      # (the Hive's second path has the bees)

func _cases() -> Array:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f792-test="): return Array(a.substr(12).split(",", false))
	return ["all", "again", "newgame", "relaxed", "spicy", "hard", "level", "bench", "fight"]

func _giz() -> Node: return Game.main.get_node("Gizmart")

## everything a buy can move, as it is right now
func _snap() -> Dictionary:
	var c: Node = Game.combat; var p: Node = Game.player; var o := {}
	for k in Game.data.unlocked: if Game.data.unlocked[k]: o["own " + str(k)] = true
	for k in Tune.MODS: if Tune.owned(k): o["mod " + k] = Tune.on(k)
	o["sprockets"] = Game.nuts(); o["nibs"] = Tune.nibs(); o["held"] = c.current
	for w in c.ORDER: o["level " + w] = c.level(w); o["xp " + w] = int(c.wdata[w].xp); o["ammo " + w] = int(c.wdata[w].ammo); o["magazine " + w] = c.max_ammo(w)
	o["hull"] = c.max_hull; o["hull now"] = c.hull; o["magnet"] = c.magnet; o["wrench dash"] = c.wrench_dash
	o["dash"] = p.dash_cool; o["glide"] = p.glide_fall
	var k := WK.stats()
	for x in k: o["wrench " + x] = snappedf(k[x], 0.0001)
	var f := Game.main.find_child("FundStatue", true, false)
	o["statue"] = f != null and not f.is_queued_for_deletion()
	o["bees"] = (Game.main.find_children("*", "Node", true, false).filter(func(n): return n.get_script() == Tune).map(func(n): return n._bees.size()) as Array).max()
	return o

func _same(what: String, was: Dictionary, now: Dictionary) -> void:
	var bad := PackedStringArray()
	for k in was: if not now.has(k) or str(now[k]) != str(was[k]): bad.append("%s: %s, now %s" % [k, was[k], now.get(k, "gone")])
	for k in now: if not was.has(k): bad.append("%s: new, %s" % [k, now[k]])
	_ok(what, bad.is_empty(), ", ".join(bad) if not bad.is_empty() else "%d values" % was.size())

## as the settings menu does (it is read again when the scene is rebuilt)
func _difficulty(d: int) -> void:
	_menus().settings.difficulty = d; _menus()._save_settings(); Game.difficulty = d

func _rich(diff: int) -> void:
	_difficulty(diff)
	_write({ nuts = 40000, nibs = 100, completed = _done(["mast"]), checkpoint_pos = _cp(1), weapons = { arc_lancer = { ammo = 0, xp = 400 } } })
	await _start_continue()
	await _secs(2.5)
	for w in Game.combat.ORDER: Game.combat.wdata[w].xp = 400
	Game.combat._store()

## both kiosks until nothing on the shelf can be bought, then a whole path for each weapon, one part switched off
func _buy_all() -> void:
	var g := _giz(); var spent := 0; var n := 0
	for i in g.kiosks.size():
		g._open(i, false); await _frames(4)
		for turn in 3:
			for r in g.rows.duplicate():
				if r.id == "bench" or Tune.MODS.has(r.id) or Game.has(r.id): continue
				var price := int(g._item(r.id).price); var had := Game.nuts()
				g._buy(r.id); n += 1; spent += price
				if Game.nuts() != had - price or not Game.has(r.id): _ok("%s costs its price once" % r.id, false, "%d to %d, price %d" % [had, Game.nuts(), price])
			await _frames(4)
		g._close(); await _frames(4)
	var nib := Tune.nibs(); var paid := 0
	for w in PATHS:
		for id in [Tune.TREE[w].root] + Tune.TREE[w].paths[PATHS[w] - 1].ids:
			if Tune.buy(id): paid += int(Tune.MODS[id].price)
			else: _ok("bench part %s" % id, false, Tune.why_not(id))
	Tune.toggle("lancer_cool")
	_ok("bought %d things and 16 bench parts" % n, n > 8 and Tune.nibs() == nib - paid, "%d sprockets, %d nibs" % [spent, paid])
	var left := (Upg.ITEMS.keys() + Fund.ITEMS.keys()).filter(func(id): return not Game.has(id))
	_ok("only what does nothing on this difficulty is left", left.is_empty() or (Game.difficulty == 2 and left == ["hull_plate_2"]), str(left))
	await _secs(2.0)

func _fill_up() -> void:
	Game.combat.refill_all(); Game.combat.heal(99)

func _setup_all() -> void:
	await _rich(1); await _setup_rest(true)
func _setup_relaxed() -> void:
	await _rich(0); await _setup_rest(false)
func _setup_spicy() -> void:
	await _rich(2); await _setup_rest(false)

func _setup_rest(long: bool) -> void:
	await _buy_all(); _fill_up()
	var was := _snap(); print("[f792] ", was)
	if long:
		var g := _giz(); g._open(0, false); await _frames(6)
		for r in g.rows: if Game.has(r.id): g._buy(r.id)
		g._close(); await _frames(6)
		_same("shop opened again, every owned thing pressed", was, _snap())
		Game.combat.hurt_player(99, null, true)
		await _wait_until(func(): return Game.combat.hull == Game.combat.max_hull and not Game.input_locked and is_equal_approx(Engine.time_scale, 1.0), 10.0)
		await _secs(1.0)
		_same("after a knockout", was, _snap())
	Game.combat.wdata["scatter_bloom"].ammo -= 5; Game.combat._store()
	st.snap.was = _snap()
	_quit(true)

func _after() -> void:
	await _secs(3.0); _same("after Quit to Title and Continue", st.snap.was, _snap())

func _check_all() -> void:
	await _after(); st.keep = st.snap.was

func _setup_again() -> void:
	await _start_continue(); await _secs(3.0)
	_same("the game closed and Continue", st.keep, _snap())
	st.snap.was = st.keep; _quit(true)

func _check_again() -> void:
	await _after()

func _setup_newgame() -> void: st.step = "check"; await _check_newgame(); _next()
func _check_newgame() -> void:
	if _menus().state == "title": _menus()._start(false)
	await _secs(3.0)
	var s := _snap()
	_ok("New Game owns nothing", Game.data.unlocked.keys().filter(func(k): return k != "arc_lancer").is_empty() and Game.nuts() == 0 and Tune.nibs() == 0 and not s.keys().any(func(k): return k.begins_with("mod ")) and s["level arc_lancer"] == 1, str(Game.data.unlocked.keys()))
	_ok("New Game has the plain stats", s.magnet == 1.0 and not s["wrench dash"] and s.dash == 0.6 and s.glide == 3.0 and is_equal_approx(s["wrench cool"], WK.BASE.cool) and s.hull == Game.combat.diff().hull and s.bees == 0 and not s.statue, str(s))

func _check_relaxed() -> void: await _after(); _difficulty(1)
func _check_spicy() -> void: await _after(); _difficulty(1)

func _setup_hard() -> void:
	await _rich(1)
	_giz()._open(0, false); await _frames(4)
	st.snap.nuts = Game.nuts() - int(_giz()._item("spring_coil").price)
	_giz()._buy("spring_coil"); _quit(false)
func _check_hard() -> void:
	await _secs(2.0)
	_ok("owned and paid for once", Game.has("spring_coil") and Game.nuts() == st.snap.nuts and Game.player.dash_cool == 0.42, "%d sprockets, want %d" % [Game.nuts(), st.snap.nuts])

func _setup_level() -> void:
	await _rich(1)
	var c: Node = Game.combat; c.wdata["arc_lancer"].xp = int(c.XP_STEPS[1]) - 1; c._store(); Game.save()
	c._add_xp("arc_lancer", 1); st.snap.lv = c.level("arc_lancer"); _quit(false)
func _check_level() -> void:
	await _secs(1.0)
	_ok("the new weapon level is in the save", Game.combat.level("arc_lancer") == st.snap.lv, "V%d, want V%d" % [Game.combat.level("arc_lancer"), st.snap.lv])

func _setup_bench() -> void:
	_write({ nuts = 100, nibs = 1, completed = _done(["mast"]), checkpoint_pos = _cp(1), mods = { lancer_cool = true, lancer_bounce = true, lancer_hot = true, lancer_twin = true } })
	_reload(true); st.step = "check"
func _check_bench() -> void:
	await _secs(2.0)
	_ok("one path left, the other paid back", Tune.path_of("arc_lancer") == 3 and not Tune.owned("lancer_bounce") and Tune.owned("lancer_twin") and Tune.nibs() == 4, "path %d, %d nibs, %s" % [Tune.path_of("arc_lancer"), Tune.nibs(), Game.data.get("mods")])

func _setup_fight() -> void:
	_write({ nuts = 700, completed = _done(PLAZA_DONE), checkpoint_pos = _cp(1) })
	await _start_continue(); _into("plaza")
	_ok("a fight is on", await _wait_until(func(): return Game.story.active, 20.0))
	await _secs(0.5)
	Game.add_nuts(150)      # (what the first bots pay)
	_giz()._open(0, false); await _frames(4); _giz()._buy("spring_coil"); _giz()._close(); await _frames(4)
	st.snap.left = Game.nuts(); _quit(true)
func _check_fight() -> void:
	await _secs(2.0)
	_ok("the coil is owned, the fight's pay isn't kept", Game.has("spring_coil") and Game.nuts() == maxi(0, int(st.snap.left) - 150), "%d sprockets, had %d" % [Game.nuts(), st.snap.left])
