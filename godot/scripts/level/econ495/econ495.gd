extends RefCounted
## econ495 (`--no-econ495` = off): Gizmart feels worth saving for. No new power, no cheaper power, no extra sprockets:
##   SHELF    what's left to buy first: blasters, then parts, each cheapest first; owned things at the bottom (the shelf
##            opened on the Scatter Bloom even when that was long owned). The Ammo Pouch comes last until a blaster that uses
##            ammo is owned. Blasters lead because a plain cheapest-first shelf talked a buyer out of both big ones
##            (tools/econ495_sum.py). The shop opens on the first thing the wallet covers
##   GOAL     the next thing on the shelf you can't pay for yet shows a bar under its price, and the shop opens on a line
##            that says what you can fit now or how far off the next one is
##   FACTS    the info line gives an upgrade's real before and after ("dash ready in 0.42 s instead of 0.6 s")
##   CHAIN    fitting a part that opens another (Hull Plate, Torque Grip) puts the next one on the shelf at once; it only
##            turned up after leaving and opening the shop again
##   AMMO     the automatic ammo top-up takes its sprockets as the shop opens, behind the panel: the info line says so
##   SPICY    Hull Plate MK II is not sold on Spicy, where only the first plate counts (it took 1,880 sprockets for nothing)
##   GIFTS    the Fix-It Fund's two gifts cost less: at 2,000 on top of the 12,450 shelf no player could reach them
##   AHEAD    walking up to a kiosk with enough for something new gets one small note, once per item (teach.gd queue: never in
##            a fight, never over talk)
## Measured with econ495_log.gd / tools/econ495_sum.py; test: `--econ495-test` (econ495_test.gd).
static var ON := not OS.get_cmdline_user_args().has("--no-econ495")

const T496 := preload("res://scripts/level/text496/text496.gd")   # text496: wording (`--no-text496`)
const GIFT_PRICE := { fund_fireworks = 250, fund_statue = 600 }
const AHEAD := 32.0            # m from a kiosk's counter that the note is asked for

static func _upg(): return load("res://scripts/systems/upgrades.gd")
static func _fund(): return load("res://scripts/systems/fixit_fund.gd")

## a gift's base price (fixit_fund.gd price())
static func gift(id: String, old: float) -> float:
	return float(GIFT_PRICE.get(id, old)) if ON else old

## upgrades.gd available(): false for a thing that would do nothing at this difficulty (owned ones are already listed)
static func useful(id: String) -> bool:
	return not (ON and id == "hull_plate_2" and Game.difficulty >= 2)

## a blaster that uses ammo is owned (the Ammo Pouch does nothing for the Arc Lancer)
static func _ammo_gun() -> bool:
	return Game.combat != null and (Game.combat.owned_weapons() as Array).any(func(w): return Game.combat.uses_ammo(w))

static func _gift(id: String) -> bool:
	return _fund().ITEMS.has(id)

static func _on_sale(giz: Node, id: String) -> bool:
	if giz._item(id).is_empty(): return false
	if giz._is_upgrade(id): return _upg().available(id)
	if _gift(id): return _fund().available(id)
	return true

## the shelf's order: [blasters by price] [parts by price] [owned as stocked] [gifts as stocked]
static func shelf(giz: Node, stock: Array) -> Array:
	if not ON: return stock
	var key := func(id: String) -> int:
		var i := stock.find(id)
		if giz._item(id).is_empty(): return 0
		if _gift(id): return 2000000 + i
		if Game.has(id): return 1000000 + i
		return (500000 if id == "ammo_pouch" and not _ammo_gun() else 0) + (100000 if giz._is_upgrade(id) else 0) + int(giz._item(id).price) * 20 + i
	var out := stock.duplicate()
	out.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return out

## what's left to want in this kiosk (no gifts), in shelf order
static func wants(giz: Node, stock: Array) -> Array:
	return shelf(giz, stock).filter(func(id): return not Game.has(id) and not _gift(id) and _on_sale(giz, id))

## the next thing on the shelf that the wallet doesn't cover yet ("" = none)
static func goal(giz: Node) -> String:
	if giz.open_i < 0: return ""
	for id in wants(giz, giz.kiosks[giz.open_i].spot.get("stock", [])):
		if int(giz._item(id).price) > Game.nuts(): return id
	return ""

static func _secs(v: float) -> String:
	return ("%.2f" % v).rstrip("0").rstrip(".")

## an upgrade's real before and after, from the knobs upgrades.gd and wrench_kit.gd move ("" = no fact to give)
static func fact(id: String) -> String:
	if not ON or Game.has(id): return ""
	var wk: Dictionary = preload("res://scripts/player/wrench_kit.gd").stats()
	var part: Dictionary = preload("res://scripts/player/wrench_kit.gd").PARTS.get(id, {})
	if part.has("cool"): return "Wrench ready in %s s instead of %s s." % [_secs(wk.cool * part.cool), _secs(wk.cool)]
	if part.has("dmg"): return "Wrench hits and slams land %d%% harder." % int(round((part.dmg - 1.0) * 100.0))
	match id:
		"hull_plate", "hull_plate_2":
			return "Hull: %d cells instead of %d." % [Game.combat.max_hull + 1, Game.combat.max_hull] if Game.combat and "max_hull" in Game.combat else ""
		"spring_coil": return "Dash ready in 0.42 s instead of 0.6 s."
		"glide_fins": return T496.v("Glides drop 2.1 m a second instead of 3 m.", "Gliding sinks 2.1 m a second instead of 3.")
		"ammo_pouch": return "30% more rounds in every blaster that uses ammo." if _ammo_gun() else T496.v("Only helps blasters that use ammo, and you don't own one yet.", "No use yet: the Arc Lancer needs no ammo. Get a second blaster first.")
		"spark_wrench": return "A wrench hit readies your dash at once."
		"scrap_magnet": return "Pickups fly in from twice as far."
	return ""

## the info line for a row (gizmart.gd _status), "" = the shop's own line
static func status(giz: Node, id: String, key: String) -> String:
	var f := fact(id)
	if f == "": return ""
	var it: Dictionary = giz._item(id)
	var short := int(it.price) - Game.nuts()
	if short <= 0: return "%s %s and it's yours." % [f, key]
	return "You need %s. %s" % [T496.more(short), f]

## the shop has just opened (gizmart.gd _open): the line under the shelf. The ammo top-up (weapons.gd) runs on the next frame.
static func opened(giz: Node, fresh: bool) -> void:
	if not ON or not giz.is_inside_tree(): return
	var had := Game.nuts()
	var tree: SceneTree = giz.get_tree()
	for _i in 2:
		await tree.process_frame
		if not is_instance_valid(giz) or giz.open_i < 0: return
	var spent := had - Game.nuts()
	# (a buy, or a move to another row, in those two frames keeps its own line)
	if giz.rows.is_empty() or not giz.rows[0].button.has_focus(): return
	for r in giz.rows:                           # the picked row is one he can pay for, if there is one
		if not Game.has(r.id) and not _gift(r.id) and r.id != "bench" and int(giz._item(r.id).price) <= Game.nuts():
			r.button.grab_focus(); break
	var line := opening(giz, fresh)
	if spent > 0: line = "Ammo topped up for %s. %s" % [T496.nuts(spent), line]
	giz.info_text = line
	giz._refresh()

static func opening(giz: Node, fresh := false) -> String:
	var stock: Array = giz.kiosks[giz.open_i].spot.get("stock", [])
	var w := wants(giz, stock)
	var new := "NEW STOCK! " if fresh else ""
	if w.is_empty(): return new + "You own every part on this shelf. Gizmart is speechless."
	var can := w.filter(func(id): return int(giz._item(id).price) <= Game.nuts())
	if not can.is_empty(): return new + ("You can afford the %s right now." % giz._item(can[0]).name if can.size() == 1 else T496.v("You can afford any of %d things here. Take your pick!", "You can afford any one of %d things right now.") % can.size())
	var g: Dictionary = giz._item(w[0])
	return new + "Next up: %s, %s to go." % [g.name, T496.nuts(int(g.price) - Game.nuts())]

## after a buy (gizmart.gd _buy): a part this one opens goes on the shelf at once, picked and pointed out
static func bought(giz: Node, id: String) -> void:
	if not ON or giz.open_i < 0: return
	var stock: Array = giz.kiosks[giz.open_i].spot.get("stock", [])
	for n in _upg().ITEMS:
		if _upg().ITEMS[n].get("needs", "") == id and stock.has(n) and _upg().available(n) and not Game.has(n):
			_chain.call_deferred(giz, n); return

static func _chain(giz: Node, n: String) -> void:
	if not is_instance_valid(giz) or giz.open_i < 0 or giz._row_button(n) != null: return
	var wallet: float = giz.wallet_shown
	var mood: String = giz.face_mood
	giz._fill(giz.kiosks[giz.open_i].spot.get("stock", []))
	giz.wallet_shown = wallet; giz.face_mood = mood; giz.face_mood_t = 1.6
	giz.shown[giz.open_i] = giz.rows.map(func(r): return r.id)
	var b: Button = giz._row_button(n)
	if b == null: return
	b.grab_focus()
	giz.info_text = "New on the shelf: %s. %s" % [giz._item(n).name, fact(n)]

## the bar under a price the wallet doesn't cover yet, on the goal's row and the picked one (gizmart.gd _draw_row)
static func bar(giz: Node, ci: CanvasItem, id: String, pr: Rect2, sel: bool, a: float) -> void:
	if not ON or not (sel or id == goal(giz)): return
	const HD := preload("res://scripts/ui/hud_draw.gd")
	var f := clampf(float(Game.nuts()) / maxf(1.0, float(giz._item(id).price)), 0.0, 1.0)
	var r := Rect2(pr.position.x + 12, pr.end.y - 9, pr.size.x - 24, 5)
	ci.draw_colored_polygon(HD.rrect(r.grow(1.5), 3.5), Color(HD.INK, a))
	if f > 0.03: ci.draw_colored_polygon(HD.rrect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), 2.5), Color(1.0, 0.82, 0.3, a))
