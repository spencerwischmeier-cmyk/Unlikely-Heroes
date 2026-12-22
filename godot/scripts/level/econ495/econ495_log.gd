extends Node
## econ495 logger (`--econ495-log=<tsv>`): the sprocket economy as it is played. Works in any run; the whole level is
##   --no-title --no-cutscenes --story-auto --flow-pace --auto-drops --no-capture --save=<name> --econ495-log=<tsv>
## (the paced ghost walk: Vesk is carried along the real route, so a kiosk is only used where the route passes one).
## A shopper buys through Gizmart's own buy path each time the route comes within NEAR m of a kiosk on its floor outside
## a fight: `--econ495-shop=order` (default: cheapest useful thing first, as most players do), `=save` (keeps to the
## dearest thing it can reach: weapons first), `=none`. `--econ495-find=<0..1>`: this much of the level's off-route pay
## (crates, laid sprockets, finds, jobs, caches: the econ audit's own rows) is added when a zone is left, so a run can
## stand for a player who explores; 0 = only what the run itself picks up.
## `--econ495-to=<zone id>`: stop when that zone comes up, so stretches of the level (`--story-from=<zone id>`) can run
## side by side. (tools/econ495_sum.py models the shopping from the `--econ-audit` rows instead.) A boss zone ends it too.
## Rows: t zone event detail wallet. Events: zone, clear, earn (per zone), kiosk, can (first time affordable, with the
## seconds since the last kiosk), buy, restock (ammo), left.
const NEAR := 14.0
const Upg := preload("res://scripts/systems/upgrades.gd")
const Giz := preload("res://scripts/systems/gizmart.gd")

var path := ""
var shop := "order"
var find := 0.0
var to := ""
var rows: PackedStringArray = []
var t := 0.0
var zi := -1
var earned := 0
var last := 0
var spent := 0
var can := {}
var at := -1
var kiosk_t := -1.0
var giz: Node
var audit: Node
var busy := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--econ495-log="): path = a.substr(14)
		elif a.begins_with("--econ495-shop="): shop = a.substr(15)
		elif a.begins_with("--econ495-find="): find = float(a.substr(15))
		elif a.begins_with("--econ495-to="): to = a.substr(13)
	last = Game.nuts()
	Game.nuts_changed.connect(_nuts)
	Game.zone_cleared.connect(func(id): _row("clear", str(id)); _flush())

func _nuts(n: int) -> void:
	if n > last: earned += n - last
	else: spent += last - n
	last = n

func _zone() -> String:
	return str(Game.story.zones[zi].id) if Game.story and zi >= 0 and zi < Game.story.zones.size() else "-"

func _row(ev: String, d: String) -> void:
	rows.append("%.0f\t%s\t%s\t%s\t%d" % [t, _zone(), ev, d, Game.nuts()])

func _flush() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")

func _ids() -> Array:
	return Giz.ITEMS.keys() + Upg.ITEMS.keys()

func _price(id: String) -> int:
	return int(giz._item(id).price)

func _physics_process(dt: float) -> void:
	t += dt
	if Game.story == null or Game.player == null: return
	if giz == null: giz = Game.main.get_node_or_null("Gizmart"); return
	if giz.kiosks.is_empty() or busy: return
	if Game.story.index != zi:
		if zi >= 0:
			if find > 0.0: _add_finds(zi)
			_row("earn", str(earned)); earned = 0
		zi = Game.story.index
		_row("zone", ""); _flush()
		if to != "" and _zone() == to: _finish(); return
		if str(Game.story.zones[mini(zi, Game.story.zones.size() - 1)].get("kind", "")) == "boss": _finish(); return
	for id in _ids():
		if can.has(id) or Game.has(id) or (Upg.ITEMS.has(id) and not Upg.available(id)): continue
		if Game.nuts() >= _price(id):
			can[id] = t; _row("can", "%s %d" % [id, _price(id)])
	var p: Vector3 = Game.player.global_position
	var k := -1
	for i in giz.kiosks.size():
		var f: Vector3 = giz.kiosks[i].front
		if Vector2(p.x - f.x, p.z - f.z).length() < NEAR and absf(p.y - f.y) < 2.5: k = i
	var fighting: bool = Game.story.active and not (Game.story.alive as Array).filter(func(b): return is_instance_valid(b) and not b.dead).is_empty()
	if k >= 0 and k != at and not fighting and (kiosk_t < 0.0 or t - kiosk_t > 20.0):
		at = k; _visit(k)
	elif k < 0: at = -1

func _add_finds(i: int) -> void:
	if audit == null:
		audit = Node.new(); audit.set_script(load("res://scripts/systems/zz_econ_audit.gd"))
		audit.zones = Game.story.zones
		for j in audit.zones.size(): audit.rows[j] = { fights = 0.0, skirmish = 0.0, setpiece = 0.0, tips = 0.0, crates = 0.0, loose = 0.0, caches = 0.0, finds = 0.0, jobs = 0.0 }
		audit._scan(Game.main); audit._finds(); audit._jobs()
	var r: Dictionary = audit.rows[i]
	var n := int((r.crates + r.loose + r.caches + r.finds + r.jobs) * find / 10.0) * 10
	if n > 0: Game.add_nuts(n)

func _visit(k: int) -> void:
	busy = true
	_row("kiosk", "%d (%s since the last)" % [k, "%.0f s" % (t - kiosk_t) if kiosk_t >= 0.0 else "first"]); kiosk_t = t
	if shop != "none":
		var before := Game.nuts()
		var w: Node = Game.main.get_node_or_null("Weapons")
		giz.open_i = k
		if w and w.has_method("_restock"): w._restock()
		if before != Game.nuts(): _row("restock", str(before - Game.nuts()))
		giz._fill(giz.kiosks[k].spot.stock)
		_row("stock", ",".join(giz.rows.map(func(r): return r.id + ("*" if Game.has(r.id) else ""))))
		for _n in 20:
			var pick := ""
			for r in giz.rows:
				var id: String = r.id
				if not (Giz.ITEMS.has(id) or Upg.ITEMS.has(id)) or Game.has(id) or Game.nuts() < _price(id): continue
				if pick == "" or (_price(id) < _price(pick)) == (shop == "order") and _price(id) != _price(pick): pick = id
			if pick == "": break
			var pr := _price(pick)
			giz._buy(pick)
			_row("buy", "%s %d" % [pick, pr])
			giz._fill(giz.kiosks[k].spot.stock)
		giz.open_i = -1
	_flush()
	busy = false

func _finish() -> void:
	if busy: return
	busy = true
	_row("earn", str(earned))
	var left := _ids().filter(func(id): return not Game.has(id))
	_row("left", "%d of %d: %s; spent %d" % [left.size(), _ids().size(), ",".join(left), spent])
	_flush(); print("[econ495] log written, %d left" % left.size())
	get_tree().create_timer(1.0, true, false, true).timeout.connect(func(): get_tree().quit())
