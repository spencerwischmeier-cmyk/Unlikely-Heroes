extends Node
## Vesk's upgrades: small kit Gizmart sells next to the weapons, so sprockets keep buying something
## all the way to the Crane Bot. Each one is owned like a weapon (Game.unlock -> Game.data.unlocked)
## and this node pushes its effect into the plain knobs on the player and combat scripts:
##   HULL PLATE / MK II   +1 hull cell each (combat.hull_bonus; Spicy only takes the first)
##   SPRING COIL          dash recharges in 0.42 s instead of 0.6 s (player.dash_cool)
##   GLIDE FINS           a gentler glide: falls at 2.1 m/s instead of 3 (player.glide_fall)
##   SPARK WRENCH         a wrench hit on a bot readies the dash at once (combat.wrench_dash)
##   AMMO POUCH           +30% magazine on every ammo weapon (combat.ammo_mult)
##   SCRAP MAGNET         sprockets, repair cells and ammo fly in from further away (combat.magnet)
## Kiosks list the ids in level shop_spots "stock"; an upgrade with `after` only shows once that story
## zone is done (the kiosk restocks), one with `needs` once that upgrade is owned. Prices follow the
## difficulty (Relaxed x0.8, Spicy x1.25) and were set from the measured income (see `--income-log`).
## Flags: `--no-upgrades` (no upgrades in the shops, none applied even if owned), `--all-upgrades`
## (debug: own them all), `--old-prices` (the prices before the 2026-12-04 economy pass), `--income-log` (prints the sprocket total at each zone clear),
## `--upgrade-test` (headless: buys each upgrade through the shop and checks its effect, then quits).

const ITEMS := {
	"hull_plate": { name = "HULL PLATE", price = 800, kind = "Upgrade", icon = "hull", color = Color(0.4, 1.0, 0.6),
		desc = "Bolt-on armor for your chassis. One extra hull cell. Slightly dented, fully legal." },
	"spring_coil": { name = "SPRING COIL", price = 600, kind = "Upgrade", icon = "dash", color = Color(0.45, 0.85, 1.0),
		desc = "A tighter coil for the dash thrusters. Dash again sooner. Do not wind the other way." },
	"glide_fins": { name = "GLIDE FINS", price = 700, kind = "Upgrade", icon = "fins", color = Color(0.7, 0.9, 1.0), after = "turbines",
		desc = "Fold-out fins for the jetpack. Your glide sinks slower and goes further. Flapping optional." },
	"ammo_pouch": { name = "AMMO POUCH", price = 850, kind = "Upgrade", icon = "ammo", color = Color(1.0, 0.6, 0.25), after = "turbines",
		desc = "A roomier belt pouch. Every blaster carries 30% more rounds. Arc Lancer not included." },
	"spark_wrench": { name = "SPARK WRENCH", price = 1100, kind = "Upgrade", icon = "wrench", color = Color(1.0, 0.85, 0.35), after = "mast",
		desc = "A charged wrench head. Every bot you whack tops your dash right back up. Swing, zip, swing." },
	"scrap_magnet": { name = "SCRAP MAGNET", price = 900, kind = "Upgrade", icon = "magnet", color = Color(1.0, 0.45, 0.45), after = "mast",
		desc = "Pulls sprockets, repair cells and ammo to you from twice as far. Keep it away from your wallet." },
	# melee202: wrench parts (stats in player/wrench_kit.gd PARTS; the wrench starts slow, these speed it up)
	"torque_grip": { name = "TORQUE GRIP", price = 700, kind = "Wrench", icon = "wrench_fast", color = Color(1.0, 0.75, 0.3),
		desc = "A rubber grip with a spring in it. Your wrench is ready to swing again sooner." },
	"heavy_head": { name = "HEAVY HEAD", price = 1000, kind = "Wrench", icon = "wrench_heavy", color = Color(1.0, 0.55, 0.3), after = "turbines",
		desc = "A solid lump of foundry iron on the end. Wrench hits and slams land 25% harder." },
	"ratchet_handle": { name = "RATCHET HANDLE", price = 1300, kind = "Wrench", icon = "wrench_ratchet", color = Color(1.0, 0.9, 0.45), after = "mast", needs = "torque_grip",
		desc = "Click-click-WHACK. A ratchet handle cuts the wrench's cooldown again. Fits over the grip." },
	"hull_plate_2": { name = "HULL PLATE MK II", price = 1500, kind = "Upgrade", icon = "hull", color = Color(0.3, 1.0, 0.85), after = "mast", needs = "hull_plate",
		desc = "A second plate over the first. One more hull cell. Now 40% more Vesk per Vesk." },
}
const PRICE_MULT := [0.8, 1.0, 1.25]   # by Game.difficulty
## Economy pass (2026-12-04, measured with --econ-audit): the level now pays ~12,500 sprockets by the boss to a
## thorough player and ~7,300 on the story path alone, against a 5,600 shop, so a story-only player owned the whole
## shop by the Crane Yard gate with ~2,800 to spare. Prices went up ~1.7x (weapons in gizmart.gd too). These are the
## old Normal prices; `--old-prices` puts them back (A/B).
const OLD_PRICES := { scatter_bloom = 300, thump_lobber = 600, seeker_hive = 900, hull_plate = 450, spring_coil = 350,
	glide_fins = 400, ammo_pouch = 500, spark_wrench = 650, scrap_magnet = 550, hull_plate_2 = 900 }

var off := OS.get_cmdline_user_args().has("--no-upgrades")
var income_log := OS.get_cmdline_user_args().has("--income-log")
var _seen := -1           # hash of Game.data.unlocked last applied (re-applies after a buy or a save loads)
var _diff := -1

static func is_off() -> bool:
	return OS.get_cmdline_user_args().has("--no-upgrades")

## Owned and switched on.
static func on(id: String) -> bool:
	return not is_off() and Game.has(id)

static func old_prices() -> bool:
	return OS.get_cmdline_user_args().has("--old-prices")

static func price(id: String) -> int:
	var base: float = OLD_PRICES.get(id, ITEMS[id].price) if old_prices() else ITEMS[id].price
	var p: float = base * PRICE_MULT[clampi(Game.difficulty, 0, 2)]
	return int(round(p / 10.0)) * 10

## Shown in a kiosk right now: its story gate is done and what it builds on is owned (owned ones stay listed).
static func available(id: String) -> bool:
	if is_off() or not ITEMS.has(id): return false
	var it: Dictionary = ITEMS[id]
	if Game.has(id): return true
	if not preload("res://scripts/level/econ495/econ495.gd").useful(id): return false   # econ495: nothing that does nothing
	if it.get("after", "") != "" and not Game.is_complete(it.after): return false
	if it.get("needs", "") != "" and not Game.has(it.needs): return false
	return true

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--all-upgrades") and not off:
		for id in ITEMS: Game.data.unlocked[id] = true
	Game.item_unlocked.connect(_on_unlocked)
	if income_log:
		Game.zone_cleared.connect(func(id): print("[income] %s cleared: %d sprockets (t=%.0fs)" % [id, Game.nuts(), Time.get_ticks_msec() / 1000.0]))
		Game.boss_started.connect(func(n): print("[income] boss %s reached: %d sprockets" % [n, Game.nuts()]))
		Game.zone_cleared.connect(_restock_log)
	if not off: Game.zone_cleared.connect(_restock_toast)
	if args.has("--upgrade-test"): _test.call_deferred()

func _process(_dt: float) -> void:
	# cheap check: re-apply when the owned set or the difficulty changes (buying, Continue, settings)
	if Game.data.unlocked.hash() != _seen or Game.difficulty != _diff: apply()

func _on_unlocked(id: String) -> void:
	if not ITEMS.has(id): return
	apply()
	var c: Node = Game.combat
	if c == null: return
	match id:
		"hull_plate", "hull_plate_2": c.heal(c.max_hull)
		"ammo_pouch": c.refill_all()

## Push every owned upgrade's effect into the player and combat scripts.
func apply() -> void:
	_seen = Game.data.unlocked.hash(); _diff = Game.difficulty
	var c: Node = Game.combat
	var p: Node = Game.player
	if c:
		var hb := (1 if on("hull_plate") else 0) + (1 if on("hull_plate_2") else 0)
		if Game.difficulty >= 2: hb = mini(hb, 1)
		c.set("hull_bonus", hb)
		c.set("ammo_mult", 1.3 if on("ammo_pouch") else 1.0)
		c.set("wrench_dash", on("spark_wrench"))
		c.set("magnet", 2.0 if on("scrap_magnet") else 1.0)
		if c.has_method("apply_difficulty"): c.apply_difficulty()
	if p:
		p.set("dash_cool", 0.42 if on("spring_coil") else 0.6)
		p.set("glide_fall", 2.1 if on("glide_fins") else 3.0)

## Owned upgrades in shop order (pause menu).
static func owned() -> Array:
	return ITEMS.keys().filter(func(id): return on(id))

# ---------------------------------------------------------------- restocks
## A zone that opens new stock pops a small HUD note.
func _restock_toast(zone: String) -> void:
	var names := []
	for id in ITEMS:
		if ITEMS[id].get("after", "") == zone and not Game.has(id): names.append(ITEMS[id].name)
	if names.is_empty() or Game.hud == null or not Game.hud.has_method("toast_small"): return
	# a note, not a lesson: the teaching director slots it into a quiet moment (and drops it if none comes)
	var show := func():
		if preload("res://scripts/level/text495/text495.gd").on: Game.hud.toast("GIZMART RESTOCKED", ", ".join(names), Color(0.55, 1.0, 0.45), 2.6)   # text495: four names ran 244 px off the screen as a title
		else: Game.hud.toast_small("GIZMART RESTOCKED: " + ", ".join(names), Color(0.55, 1.0, 0.45))
		return 1.9
	get_tree().create_timer(4.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): preload("res://scripts/systems/teach.gd").request("restock_" + zone, show, { prio = 3, ttl = 40.0, persist = false }))

func _restock_log(zone: String) -> void:
	for id in ITEMS:
		if ITEMS[id].get("after", "") == zone: print("[income]   restock: %s (%d)" % [id, price(id)])

# ---------------------------------------------------------------- icons
## Upgrade emblems for the Gizmart rows and the pause menu (the HUD icon set where one fits).
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color, a := 1.0) -> void:
	const HD := preload("res://scripts/ui/hud_draw.gd")
	var ink := Color(HD.INK, a)
	match kind:
		"wrench":   # an open-end wrench on a slant with a spark
			var d := Vector2(0.7, -0.7).normalized()
			var n := Vector2(-d.y, d.x)
			ci.draw_line(c - d * s * 0.85, c + d * s * 0.45, ink, s * 0.42, true)
			ci.draw_line(c - d * s * 0.85, c + d * s * 0.45, Color(col, a), s * 0.26, true)
			var h := c + d * s * 0.55
			ci.draw_circle(h, s * 0.42, ink, true, -1, true)
			ci.draw_circle(h, s * 0.33, Color(col, a), true, -1, true)
			ci.draw_colored_polygon(PackedVector2Array([h + d * s * 0.05 + n * s * 0.15, h + d * s * 0.5 + n * s * 0.2, h + d * s * 0.5 - n * s * 0.2, h + d * s * 0.05 - n * s * 0.15]), ink)
			ci.draw_circle(c - d * s * 0.85, s * 0.16, ink, true, -1, true)
		"wrench_fast", "wrench_heavy", "wrench_ratchet":   # melee202: the wrench with a mark for each part
			draw_icon(ci, "wrench", c + Vector2(0.12, 0.1) * s, s * 0.85, col, a)
			match kind:
				"wrench_fast":   # speed lines trailing the head
					for k in 3:
						var y := (-0.75 + k * 0.32) * s
						ci.draw_line(c + Vector2(-1.0 * s, y), c + Vector2((-0.55 + k * 0.08) * s, y), ink, s * 0.2, true)
						ci.draw_line(c + Vector2(-1.0 * s, y), c + Vector2((-0.55 + k * 0.08) * s, y), Color(1, 1, 1, a), s * 0.1, true)
				"wrench_heavy":   # a weight block on the head
					var r := Rect2(c + Vector2(0.2, -1.05) * s, Vector2(0.75, 0.5) * s)
					ci.draw_rect(r.grow(s * 0.08), ink); ci.draw_rect(r, Color(0.75, 0.78, 0.85, a))
				"wrench_ratchet":   # a gear by the handle
					var g := c + Vector2(-0.6, 0.6) * s
					ci.draw_circle(g, s * 0.42, ink, true, -1, true)
					for k in 6:
						var an := TAU * k / 6.0
						ci.draw_line(g, g + Vector2(cos(an), sin(an)) * s * 0.4, Color(col, a), s * 0.16, true)
					ci.draw_circle(g, s * 0.24, Color(col, a), true, -1, true)
					ci.draw_circle(g, s * 0.1, ink, true, -1, true)
		"magnet":   # a horseshoe magnet with silver tips
			ci.draw_arc(c + Vector2(0, 0.1) * s, s * 0.55, 0, PI, 20, ink, s * 0.5, true)
			ci.draw_arc(c + Vector2(0, 0.1) * s, s * 0.55, 0, PI, 20, Color(col, a), s * 0.34, true)
			for sx in [-1.0, 1.0]:
				ci.draw_rect(Rect2(c + Vector2(sx * 0.55 - 0.2, -0.85) * s, Vector2(0.4, 0.95) * s), ink)
				ci.draw_rect(Rect2(c + Vector2(sx * 0.55 - 0.13, -0.3) * s, Vector2(0.26, 0.4) * s), Color(col, a))
				ci.draw_rect(Rect2(c + Vector2(sx * 0.55 - 0.13, -0.78) * s, Vector2(0.26, 0.42) * s), Color(0.9, 0.93, 1.0, a))
		"fins":   # a pair of swept wings
			for sx in [-1.0, 1.0]:
				var pts := PackedVector2Array([c + Vector2(sx * 0.1, -0.2) * s, c + Vector2(sx * 1.0, -0.65) * s, c + Vector2(sx * 0.8, 0.05) * s, c + Vector2(sx * 0.95, 0.55) * s, c + Vector2(sx * 0.1, 0.35) * s])
				var grow := PackedVector2Array()
				for q in pts: grow.append(c + (q - c) * 1.12)
				ci.draw_colored_polygon(grow, ink)
				ci.draw_colored_polygon(pts, Color(col, a))
			ci.draw_circle(c + Vector2(0, 0.05) * s, s * 0.22, ink, true, -1, true)
		_:
			HD.icon(ci, kind, c, s, col, a)

# ---------------------------------------------------------------- headless test
## --upgrade-test: starts from an empty wallet and no upgrades (in memory; nothing read from the
## shared save), buys each upgrade through Gizmart's own buy path and checks the knob it moves.
func _test() -> void:
	# never touch the shared save.json: tests run side by side
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://upgrade_test.json"
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return   # (the mesh batcher finishes its threads first)
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	var c: Node = Game.combat
	var p: Node = Game.player
	var lines := []
	if g == null or c == null or p == null:
		print("[upgrade-test] FAIL: no shop / combat / player"); get_tree().quit(1); return
	if off:
		# --no-upgrades: owned or not, nothing shows in the shops and nothing applies
		for id in ITEMS: Game.data.unlocked[id] = true
		apply()
		var ok: bool = ITEMS.keys().all(func(id): return not available(id)) and c.hull_bonus == 0 and c.ammo_mult == 1.0 \
			and not c.wrench_dash and c.magnet == 1.0 and p.dash_cool == 0.6 and p.glide_fall == 3.0
		print("[upgrade-test] %s: --no-upgrades leaves the shops and Vesk untouched" % ("ALL PASS" if ok else "FAILED"))
		get_tree().quit(0 if ok else 1); return
	for id in ITEMS: Game.data.unlocked.erase(id)
	for z in ["turbines", "mast"]: Game.data.completed.erase("%s:%s" % [Game.data.level, z])
	Game.difficulty = 1
	apply()
	Game.data.nuts = 0
	const WK := preload("res://scripts/player/wrench_kit.gd")
	var wk0: Dictionary = WK.stats()
	var base := { hull = c.max_hull, dash = p.dash_cool, glide = p.glide_fall, ammo = c.max_ammo_of("scatter_bloom", 0), magnet = c.magnet }
	var check := func(ok: bool, what: String) -> void:
		lines.append("%s %s" % ["PASS" if ok else "FAIL", what])
	# gates: the late stock is hidden until the story gets there
	check.call(not available("glide_fins") and not available("spark_wrench") and available("hull_plate"), "gated stock hidden before turbines / mast")
	check.call(not available("hull_plate_2"), "MK II plate hidden until the first plate is owned")
	check.call(WK.old() or (is_equal_approx(wk0.cool, WK.BASE.cool) and is_equal_approx(wk0.dmg, 1.0)), "wrench starts slow (%.2f s cool-down)" % wk0.cool)
	check.call(not available("heavy_head") and not available("ratchet_handle") and available("torque_grip"), "wrench parts: grip on sale at the start, head / ratchet gated")
	Game.complete("turbines"); Game.complete("mast")
	check.call(available("glide_fins") and available("spark_wrench"), "restock after turbines / mast")
	g.open_i = 0
	# too poor: nothing bought
	g._buy("hull_plate")
	check.call(not Game.has("hull_plate"), "can't buy without sprockets")
	for id in ITEMS:
		Game.data.nuts = price(id)
		var hull_before: int = c.max_hull
		g._buy(id)
		var ok: bool = Game.has(id) and Game.nuts() == 0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		match id:
			"hull_plate", "hull_plate_2": ok = ok and c.max_hull == hull_before + 1 and c.hull == c.max_hull
			"spring_coil": ok = ok and p.dash_cool < base.dash
			"glide_fins": ok = ok and p.glide_fall < base.glide
			"ammo_pouch": ok = ok and c.max_ammo_of("scatter_bloom", 0) > base.ammo
			"spark_wrench": ok = ok and c.wrench_dash
			"torque_grip", "ratchet_handle": ok = ok and WK.stats().cool < wk0.cool
			"heavy_head": ok = ok and WK.stats().dmg > wk0.dmg
			"scrap_magnet": ok = ok and c.magnet > base.magnet
		check.call(ok, "%s bought for %d and applied" % [id, price(id)])
	# buying twice does nothing
	Game.data.nuts = 5000; g._buy("hull_plate")
	check.call(Game.nuts() == 5000, "an owned upgrade can't be bought again")
	# the spark wrench: a wrench hit on a bot readies the dash
	p.dash_cd = 0.5
	var bot: Node = null
	for t in get_tree().get_nodes_in_group("targets"):
		if not t.dead and not t.is_in_group("crate") and not t.is_in_group("boss"): bot = t; break
	if bot:
		var o: Vector3 = bot.center() - Vector3(0, 0.8, 0) - Vector3(0, 0, 1.0)
		c.melee(o, Vector3(0, 0, 1))
		check.call(p.dash_cd <= 0.0, "spark wrench: wrench hit refills the dash")
	else: lines.append("SKIP spark wrench live hit (no bot in reach)")
	# melee202: all three wrench parts stack; a find part from a later level can be granted once and stacks on top
	var wk1: Dictionary = WK.stats()
	check.call(is_equal_approx(wk1.cool, WK.BASE.cool * 0.78 * 0.72) and is_equal_approx(wk1.dmg, 1.25), "wrench parts stack (%.2f s, x%.2f)" % [wk1.cool, wk1.dmg])
	check.call(not WK.grant_find("torque_grip") and WK.grant_find("gyro_bearing") and not WK.grant_find("gyro_bearing") and WK.stats().cool < wk1.cool, "later-level find part grants once and stacks")
	Game.data.unlocked.erase("gyro_bearing")
	check.call(WK.finds().size() >= 4 and WK.finds().all(func(id): return not ITEMS.has(id)), "find parts never sold in a shop")
	var hb: int = c.hull_bonus
	Game.difficulty = 2; apply()
	check.call(c.hull_bonus == mini(hb, 1), "Spicy takes only one hull plate")
	Game.difficulty = 1; apply()
	g.open_i = -1
	var fails := lines.filter(func(l): return l.begins_with("FAIL")).size()
	for l in lines: print("[upgrade-test] ", l)
	print("[upgrade-test] %s: %d checks, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", lines.size(), fails])
	get_tree().quit(0 if fails == 0 else 1)
