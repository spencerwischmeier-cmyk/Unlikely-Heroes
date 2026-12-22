extends Node
## `--econ495-test` (with --no-title --no-bots --no-cutscenes --save=<own>): the shop's econ495 rules through its own open and buy
## paths, then quits. With --no-econ495 it checks that the old shop is back.
const E495 := preload("res://scripts/level/econ495/econ495.gd")
const Upg := preload("res://scripts/systems/upgrades.gd")
const Giz := preload("res://scripts/systems/gizmart.gd")
const Fund := preload("res://scripts/systems/fixit_fund.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
var fails := 0
var n := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	n += 1
	if not ok: fails += 1
	print("[econ495-test] %s %s" % ["PASS" if ok else "FAIL", what])

func _reset(zones := [], owned := []) -> void:
	for id in Giz.ITEMS.keys() + Upg.ITEMS.keys() + Fund.ITEMS.keys(): Game.data.unlocked.erase(id)
	for z in ["turbines", "mast"]: Game.data.completed.erase("%s:%s" % [Game.data.level, z])
	for z in zones: Game.data.completed["%s:%s" % [Game.data.level, z]] = true
	for id in owned: Game.unlock(id)

func _run() -> void:
	if not await F.wait(self, 4.0): return
	var g: Node = Game.main.get_node("Gizmart")
	var names := func() -> Array: return g.rows.map(func(r): return r.id)
	Game.difficulty = 1
	if not E495.ON:
		_reset(["turbines", "mast"], ["scatter_bloom"])
		g._open(0, false)
		_check(names.call()[0] == "scatter_bloom", "old shelf order")
		_check(Fund.price("fund_statue") == 1300 and E495.fact("spring_coil") == "", "old gift price, no facts")
		g._close()
		Game.difficulty = 2; Game.unlock("hull_plate")
		_check(Upg.available("hull_plate_2"), "old: MK II on sale on Spicy")
		_done(); return
	# prices of anything with power are untouched
	_check(Upg.price("hull_plate") == 800 and Upg.price("hull_plate_2") == 1500 and int(g._item("seeker_hive").price) == 1500, "power prices unchanged")
	# shelf
	_reset()
	Game.data.nuts = 681
	g._open(0, false)
	_check(names.call() == ["scatter_bloom", "thump_lobber", "spring_coil", "torque_grip", "hull_plate", "bench"], "blasters, then parts, cheapest first: %s" % str(names.call()))
	if not await F.wait(self, 0.2): return
	_check(g.info_text.contains("2 things"), "opens on what you can afford: %s" % g.info_text)
	_check(E495.goal(g) == "thump_lobber", "the goal is the next blaster (%s)" % E495.goal(g))
	g._row_button("spring_coil").grab_focus()
	_check(g.info_text.contains("0.42 s") and is_equal_approx(Game.player.dash_cool, 0.6), "a fact, not a pitch: %s" % g.info_text)
	g._press_buy("spring_coil")
	if not await F.wait(self, 0.1): return
	_check(Game.nuts() == 81 and Game.has("spring_coil") and is_equal_approx(Game.player.dash_cool, 0.42), "bought the coil, the fact was true")
	g._close()
	if not await F.wait(self, 0.3): return
	g._open(0, false)
	if not await F.wait(self, 0.2): return
	_check(g.info_text == "Next up: SCATTER BLOOM, 419 sprockets to go.", "names the next goal: %s" % g.info_text)
	_check(names.call().find("spring_coil") > names.call().find("thump_lobber"), "owned goes to the bottom")
	g._close()
	# the pouch waits for a blaster that uses ammo, and says why
	_reset(["turbines"])
	g._open(0, false)
	var up: Array = names.call()
	_check(up.find("ammo_pouch") > up.find("heavy_head") and (E495.fact("ammo_pouch").begins_with("No use yet") or E495.fact("ammo_pouch").begins_with("Only helps")), "ammo pouch last without an ammo blaster")
	g._close()
	Game.unlock("scatter_bloom")
	if not await F.wait(self, 0.2): return
	g._open(0, false)
	up = names.call()
	_check(up.find("ammo_pouch") < up.find("heavy_head") and E495.fact("ammo_pouch").begins_with("30%"), "in its place with one")
	g._close()
	# chain: the grip brings the ratchet, the plate brings MK II, with the shop still open
	_reset(["turbines", "mast"])
	Game.data.nuts = 5000
	g._open(1, false)
	_check(not names.call().has("ratchet_handle") and not names.call().has("hull_plate_2"), "chained parts hidden at first")
	g._row_button("torque_grip").grab_focus(); g._press_buy("torque_grip")
	if not await F.wait(self, 0.3): return
	_check(names.call().has("ratchet_handle") and g._row_button("ratchet_handle").has_focus(), "the grip puts the ratchet on the shelf")
	_check(g.info_text.contains("0.35 s instead of 0.48 s"), "with its real numbers: %s" % g.info_text)
	g._press_buy("hull_plate")
	if not await F.wait(self, 0.3): return
	_check(names.call().has("hull_plate_2") and Game.nuts() == 5000 - 700 - 800, "the plate puts MK II on the shelf, nothing charged twice")
	g._close()
	_reset([], ["scatter_bloom"])
	Game.data.nuts = 650
	g._open(0, false)
	if not await F.wait(self, 0.2): return
	_check(names.call()[0] == "thump_lobber" and g._row_button("spring_coil").has_focus() and g.info_text.contains("SPRING COIL"), "opens on the thing he can pay for: %s" % g.info_text)
	g._close()
	# ammo top-up is told
	_reset(["turbines"], ["scatter_bloom"])
	Game.data.nuts = 1000; Game.combat.wdata["scatter_bloom"].ammo = 0
	if not await F.wait(self, 0.3): return
	g._open(0, false)
	if not await F.wait(self, 0.3): return
	_check(Game.nuts() == 952 and g.info_text.contains("Ammo topped up for 48 sprockets"), "ammo top-up told: %s" % g.info_text)
	g._close()
	# everything owned
	_reset(["turbines", "mast"], Giz.ITEMS.keys() + Upg.ITEMS.keys())
	Game.data.nuts = 900
	g._open(1, false)
	if not await F.wait(self, 0.3): return
	_check(g.info_text.contains("every part") and E495.goal(g) == "", "full shelf: %s" % g.info_text)
	g._press_buy("fund_fireworks"); g._press_buy("fund_statue")
	if not await F.wait(self, 0.1): return
	g._press_buy("fund_statue")
	_check(Game.has("fund_fireworks") and Game.has("fund_statue") and Game.nuts() == 50, "both gifts for 850 (left %d)" % Game.nuts())
	g._close()
	# Spicy: MK II would do nothing
	_reset(["turbines", "mast"], ["hull_plate"])
	Game.difficulty = 2
	_check(not Upg.available("hull_plate_2") and Upg.available("ratchet_handle") == false, "Spicy: MK II not sold")
	Game.difficulty = 1
	_check(Upg.available("hull_plate_2"), "Normal: MK II sold")
	# the note on the way in
	_reset()
	var live: Node = Game.level.get_node("Econ495")
	Game.data.nuts = 650
	Game.player.global_position = g.kiosks[0].front + Vector3(6, 0.2, 0)
	_check(live.near() == 0 and live.fresh(0) == ["scatter_bloom", "spring_coil"], "ahead: %s" % str(live.fresh(0)))
	live._show(0)
	_check(live.fresh(0).is_empty(), "told once")
	Game.data.nuts = 720
	_check(live.fresh(0) == ["torque_grip"], "a new price reached is new")
	_done()

func _done() -> void:
	print("[econ495-test] %s: %d checks, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", n, fails])
	get_tree().quit(0 if fails == 0 else 1)
