extends Node
## Sprocket economy audit (headless, `--econ-audit`): tallies every sprocket source on the level against the
## story order and prints when each Gizmart item becomes affordable, then quits. Nothing changes in the game.
## Use: godot --headless --path . -- --no-title --no-cutscenes --no-capture --save=<name> --econ-audit [--set-difficulty=relaxed|normal|spicy]
## (not with --no-bots: that turns the story off, and its zones are what the audit counts by)
## What it counts (one sprocket pickup = 10 sprockets):
##   fights     every bot in a story zone's waves / guards / squads / steps (the final zone list in Game.story,
##              after the area files rewrote it), at the per-kind pickups in KIND_NUTS (mirrors the enemy scripts)
##   skirmish   route_skirmish.gd SPOTS bots, at their route
##   setpiece   drum / lift payouts, the boss's own drop
##   tips       liberation.gd AREAS tips (a citizen walks up after the area's zone: everyone gets them)
##   crates     the Crates node's live crates (crates.gd pay_range: the mean is used), by position
##   loose      placed sprocket pickups (terrace_life 5 each, garden_life / mast_fx 10, docks anim its value)
##   caches     w_secrets secret caches (14 pickups each), by position
##   finds      FINDS below (one-time polish finds that pay out; the values mirror the *_polish.gd files)
##   jobs       side_jobs.gd JOBS first-clear pay + the six spy cams
##   style      style bonuses, hit-chain and Dodger combo pay: an estimate (STYLE_* of the fight drops)
## Positions are put at the story zone whose rect is nearest (that is when the player first gets there).
## Two players are modelled: "story" (story path only: fights, set pieces, tips, half the crates and a quarter
## of the loose pickups it walks past, a few style bonuses) and "thorough" (everything). Each buys greedily in
## BUY_ORDER at a kiosk it has reached, before the boss; then, with the whole shop owned, the Fix-It Fund
## (systems/fixit_fund.gd, the late sink) when it is on.

const KIND_NUTS := { roller = 4, plated = 7, hornet = 8, patch = 6, welder = 8, hoarder = 9, crew = 15, chief = 36 }
## one-time finds that pay sprockets: zone they sit by, pickups (x10), file
const FINDS := [
	{ id = "lucky_clank", zone = "junkyard", n = 16, src = "junkyard/junk_opening.gd" },
	{ id = "plaza_lookout", zone = "plaza", n = 10, src = "plaza/plaza_polish.gd" },
	{ id = "busker_cart", zone = "plaza", n = 12, src = "plaza/plaza_polish.gd" },
	{ id = "fish_scale", zone = "docks", n = 6, src = "plaza/plaza_polish.gd" },
	{ id = "steamer", zone = "terrace", n = 8, src = "terrace/terrace_polish.gd" },
	{ id = "pepper_sack", zone = "terrace", n = 12, src = "terrace/terrace_polish.gd" },
	{ id = "topiary", zone = "gardens", n = 10, src = "terrace/terrace_polish.gd" },
	{ id = "koi_feeder", zone = "gardens", n = 8, src = "terrace/terrace_polish.gd" },
	{ id = "pylon_phone", zone = "mast_pylon", n = 8, src = "yard/yard_polish.gd" },
	{ id = "pylon_perch", zone = "mast_pylon", n = 10, src = "yard/yard_polish.gd" },
	{ id = "punch_clock", zone = "yard_gate", n = 10, src = "yard/yard_polish.gd" },
	{ id = "unit42", zone = "yard_row", n = 12, src = "yard/yard_polish.gd" },
	{ id = "suggestion_box", zone = "yard_row", n = 10, src = "yard/yard_polish.gd" },
	{ id = "crash_board", zone = "dodger_launch", n = 6, src = "sky/sky_polish.gd" },
	{ id = "card_game", zone = "turbines", n = 9, src = "sky/sky_polish.gd" },
	{ id = "dish_radio", zone = "mast", n = 7, src = "sky/sky_polish.gd" },
]
const SETPIECE_PAY := { sp_drum = 6, sp_lift = 5 }
const BOSS_PAY := 30
const STYLE_STORY := 0.04
const STYLE_THOROUGH := 0.08
const STORY_CRATES := 0.5
const STORY_LOOSE := 0.25
const BUY_ORDER := ["scatter_bloom", "hull_plate", "torque_grip", "spring_coil", "thump_lobber", "glide_fins", "ammo_pouch",
	"heavy_head", "seeker_hive", "spark_wrench", "ratchet_handle", "scrap_magnet", "hull_plate_2"]
const Upg := preload("res://scripts/systems/upgrades.gd")
const Giz := preload("res://scripts/systems/gizmart.gd")
const Fund := preload("res://scripts/systems/fixit_fund.gd")

var zones: Array = []
var rows := {}       # zone index -> { fights, skirmish, setpiece, tips, crates, loose, caches, finds, jobs }
var notes: Array = []

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--econ-audit"):
		set_process(false); return
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://econ_audit.json"
	_run.call_deferred()

func _run() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return   # the level, crates and area files are built by then
	if Game.story == null: print("[econ] FAIL: no story"); get_tree().quit(1); return
	zones = Game.story.get("zones")
	if zones.is_empty(): print("[econ] FAIL: the story has no zones (--no-bots turns it off): run the audit without --no-bots"); get_tree().quit(1); return
	for i in zones.size(): rows[i] = { fights = 0.0, skirmish = 0.0, setpiece = 0.0, tips = 0.0, crates = 0.0, loose = 0.0, caches = 0.0, finds = 0.0, jobs = 0.0 }
	_fights(); _skirmish(); _setpieces(); _tips(); _scan(Game.main); _finds(); _jobs()
	_report()
	get_tree().quit(0)

# ---------------------------------------------------------------- sources
func _bots_in(v) -> float:
	var n := 0.0
	if v is Dictionary:
		for k in v:
			if KIND_NUTS.has(k) and (v[k] is int or v[k] is float): n += float(KIND_NUTS[k]) * float(v[k])
			elif v[k] is Dictionary or v[k] is Array: n += _bots_in(v[k])
	elif v is Array:
		for x in v: n += _bots_in(x)
	return n

func _fights() -> void:
	for i in zones.size():
		var z: Dictionary = zones[i]
		var n := 0.0
		for key in ["waves", "guards", "squads", "steps"]: n += _bots_in(z.get(key, []))
		rows[i].fights += n * 10.0

func _skirmish() -> void:
	var rs := preload("res://scripts/systems/route_skirmish.gd")
	if OS.get_cmdline_user_args().has("--no-route-skirmish"): return
	for s in rs.SPOTS:
		var n := 0.0
		for b in s.bots: n += KIND_NUTS.get(b, 4)
		var isl = Game.level.get("islands").get(s.island) if Game.level.get("islands") is Dictionary else null
		var i := _zone_at(Vector3((isl as Rect2).get_center().x, s.y, (isl as Rect2).get_center().y)) if isl is Rect2 else _zone_index(s.after)
		rows[i].skirmish += n * 10.0

func _setpieces() -> void:
	for i in zones.size():
		var id: String = zones[i].get("id", "")
		if SETPIECE_PAY.has(id): rows[i].setpiece += SETPIECE_PAY[id] * 10.0
		if zones[i].get("kind", "") == "boss": rows[i].setpiece += BOSS_PAY * 10.0

func _tips() -> void:
	if OS.get_cmdline_user_args().has("--no-liberation"): return
	var lib := preload("res://scripts/systems/liberation.gd")
	for a in lib.AREAS:
		var i := _zone_index(lib.AREAS[a].zone)
		if i >= 0: rows[i].tips += lib.AREAS[a].tip * 10.0

func _scan(n: Node) -> void:
	if n == null: return
	var sc: Script = n.get_script()
	var path: String = sc.resource_path if sc else ""
	if path.ends_with("crates.gd") and n.get("crates") is Array:
		for c in n.crates:
			if not is_instance_valid(c): continue
			var pr: Vector2i = n.pay_range(c.big)
			rows[_zone_at(c.global_position)].crates += (pr.x + pr.y) * 5.0     # the mean pickups x10
	elif n.get("sprockets") is Array and path != "":
		for s in n.sprockets:
			var node: Node3D = s.get("node", s.get("n"))
			if node == null or not is_instance_valid(node): continue
			var v := 10.0
			if path.ends_with("terrace_life.gd"): v = 5.0
			elif s.has("value"): v = float(s.value)
			rows[_zone_at(node.global_position)].loose += v
	elif n.get("caches") is Array:
		for c in n.caches: rows[_zone_at(c.pos)].caches += 140.0
	elif n.get("pen_cages") is Array and (n.pen_cages as Array).size() > 0:
		var p: Vector3 = (n.pen_cages[0].node as Node3D).global_position
		rows[_zone_at(p)].finds += 60.0 * (n.pen_cages as Array).size()
		notes.append("holding pen release: %d cages x 60" % (n.pen_cages as Array).size())
	for ch in n.get_children(): _scan(ch)

func _finds() -> void:
	for f in FINDS:
		var i := _zone_index(f.zone)
		if i < 0: notes.append("find %s: zone %s not in the story" % [f.id, f.zone]); continue
		rows[i].finds += f.n * 10.0

func _jobs() -> void:
	if OS.get_cmdline_user_args().has("--no-challenges"): return
	var sj := preload("res://scripts/systems/side_jobs.gd")
	var where := { sprint = "plaza", cams = "plaza", courier = "gardens", gallery = "docks", stamps = "yard_row" }
	for j in sj.active():
		var i := _zone_index(where.get(j.id, "plaza"))
		rows[maxi(i, 0)].jobs += float(j.nuts) * 10.0 + (120.0 if j.id == "cams" else 0.0)

# ---------------------------------------------------------------- zones
func _zone_index(id: String) -> int:
	for i in zones.size(): if zones[i].get("id", "") == id: return i
	return -1

## the story zone whose rect is nearest (XZ, height breaks ties); the earliest wins a tie
func _zone_at(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in zones.size():
		var r = zones[i].get("rect")
		if not (r is Rect2): continue
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
		var d := q.distance_to(Vector2(p.x, p.z)) + absf(p.y - float(zones[i].get("y", 0.0))) * 0.5
		if d < bd - 0.01: bd = d; best = i
	return best

# ---------------------------------------------------------------- report
func _story(r: Dictionary) -> float:
	return r.fights * (1.0 + STYLE_STORY) + r.skirmish + r.setpiece + r.tips + r.crates * STORY_CRATES + r.loose * STORY_LOOSE

func _all(r: Dictionary) -> float:
	return r.fights * (1.0 + STYLE_THOROUGH) + r.skirmish + r.setpiece + r.tips + r.crates + r.loose + r.caches + r.finds + r.jobs

func _price(id: String) -> int:
	if Giz.ITEMS.has(id): return int(Upg.OLD_PRICES[id]) if Upg.old_prices() else int(Giz.ITEMS[id].price)
	return Upg.price(id)

func _kiosk_zone(id: String) -> int:
	var best := 99
	for s in Game.level.get("shop_spots"):
		if (s.stock as Array).has(id): best = mini(best, _zone_at(s.pos))
	return best

func _report() -> void:
	var diff: String = ["Relaxed", "Normal", "Spicy"][clampi(Game.difficulty, 0, 2)]
	print("[econ] ==== sprocket audit (%s) ====" % diff)
	print("[econ] | # | zone | fights | skirm | setp | tips | crates | loose | caches | finds | jobs | story cum | thorough cum |")
	var cs := 0.0
	var ca := 0.0
	var tot := {}
	for i in zones.size():
		var r: Dictionary = rows[i]
		for k in r: tot[k] = tot.get(k, 0.0) + r[k]
		cs += _story(r); ca += _all(r)
		print("[econ] | %d | %s | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d |" % [i, zones[i].get("id", "?"), r.fights, r.skirmish, r.setpiece, r.tips, r.crates, r.loose, r.caches, r.finds, r.jobs, cs, ca])
	print("[econ] totals: ", JSON.stringify(tot))
	for n in notes: print("[econ] note: ", n)
	# the shop
	var ids: Array = BUY_ORDER.filter(func(id): return Giz.ITEMS.has(id) or (Upg.ITEMS.has(id) and not Upg.is_off()))
	var shop := 0
	for id in ids: shop += _price(id)
	var boss := _zone_index("yard")
	var pre_s := 0.0
	var pre_a := 0.0
	for i in boss: pre_s += _story(rows[i]); pre_a += _all(rows[i])
	print("[econ] shop total %d; by the boss: story %d (%.2fx), thorough %d (%.2fx)" % [shop, pre_s, pre_s / shop, pre_a, pre_a / shop])
	var gifts: Array = [] if Fund.is_off() else Fund.ITEMS.keys()
	var fund := 0
	for id in gifts: fund += Fund.price(id)
	if fund > 0: print("[econ] late sink (Fix-It Fund, after the mast): %d" % fund)
	for who in ["story", "thorough"]:
		var wallet := 0.0
		var owned := {}
		var spent := 0
		var line := []
		var gave := 0
		for i in boss:     # (the boss row is what drops in and after the fight: not spendable before it)
			wallet += _story(rows[i]) if who == "story" else _all(rows[i])
			for id in ids + gifts:
				if gifts.has(id):
					# the fund only once the whole shop is owned (it is what's left to want)
					if owned.size() < ids.size() or owned.has(id) or _zone_index(Fund.ITEMS[id].after) > i: continue
					if wallet >= Fund.price(id):
						wallet -= Fund.price(id); owned[id] = i; gave += Fund.price(id)
						line.append("%s@%s" % [id, zones[i].get("id", "?")])
					continue
				if owned.has(id) or _kiosk_zone(id) > i: continue
				var it: Dictionary = Upg.ITEMS.get(id, {})
				if it.get("after", "") != "" and _zone_index(it.after) > i: continue
				if it.get("needs", "") != "" and not owned.has(it.needs): continue
				if wallet >= _price(id):
					wallet -= _price(id); owned[id] = i; spent += _price(id)
					line.append("%s@%s" % [id, zones[i].get("id", "?")])
		print("[econ] %s player buys: %s" % [who, ", ".join(line)])
		var shop_owned: int = owned.keys().filter(func(k): return not gifts.has(k)).size()
		print("[econ] %s player: %d/%d items, %d of %d sprockets of shop (%.0f%%), fund %d of %d, %d left over at the boss" % [who, shop_owned, ids.size(), spent, shop, 100.0 * spent / shop, gave, fund, wallet])
