extends Node
## Fight-space hazards: each story fight area gets a few things to fight WITH, tuned to the place
## (pieces in scripts/level/hazards/kinds.gd, shared meshes/materials in look.gd):
##   Junkyard        scrap fuel cans (volt barrels), an old boiler vent, a scrap-plate barricade
##   Dock Plaza      fizz-gas canisters, a street steam grate, a market-crate barricade, a crate on a jib
##   Cargo Docks     two cargo crates dangling from jibs, volt drums, a cargo-crate barricade
##   Market Terrace  canisters, a steam grate, a crate barricade
##   Roof Gardens    two irrigation sprinklers that short bots out, a water geyser grate
##   Yard Gate / Container Row   magnet cranes, volt barrels, steam vents, a concrete barricade
##   Relay Pylon     a live cable junction, a counterweight on a jib, cable-drum cover (level/hazards/pylon_kinds.gd;
##                   the Crew Chief reacts to them, chars/chief_kit.gd; `--no-chief-hazards` leaves the deck bare)
##   Pier C          volt drums where the turbines' last squad lands (level/areas/x_encounters.gd puts them in the level's
##                   "hazard_extra" meta: { id: { rect, y, theme, items } } for islands that are no fight zone's rect)
## Bots blunder into them too (vents and sprinklers run on a timer during a fight, barrels go up when a bot
## blows up beside them, the Plated Roller's return blast sets them off). A kill by a hazard pays the
## "env_kill" style bonus ("ENVIRONMENTAL!", systems/fight_reward.gd) and every hazard hit feeds the hit
## chain (bot hits). Used-up pieces come back when the next wave rolls in (and a while after a fight).
##
## Placement: each piece is given as an offset from its zone's centre (so it follows the Spread layout).
## A few physics frames after load every spot is checked against the real level: it must have floor at the
## zone's height, room for the piece (box query) and stay 2.5 m clear of switches, gates, rails, hooks,
## checkpoints, bounce pads and shops; if not, it is nudged up to 2.5 m, else skipped (logged).
##
## Flags: `--no-hazards` (off), `--hazard-log` (placements, triggers, env kills), `--hazard-map` (ASCII floor
## maps of the fight zones, then quits), `--hazard-test` (headless check of every hazard kind, then quits;
## use with --no-bots --no-title), `--hazard-shot=<zone>:<file.png>` (an overview of a zone's pieces with one
## of each going off, saved after a moment; needs a rendering run, e.g. xvfb-run with gl_compatibility).

const Kinds := preload("res://scripts/level/hazards/kinds.gd")
const PylonKinds := preload("res://scripts/level/hazards/pylon_kinds.gd")

const LAYOUT := {
	"junkyard": { theme = "junk", items = [
		["barrel", Vector2(-6, -7)], ["barrel", Vector2(-5.1, -6.3)],
		["barrel", Vector2(9, -4)], ["barrel", Vector2(9.9, -3.3)],
		["vent", Vector2(4, -8)],
		["cover", Vector2(-7, 3), { yaw = 0.15 }] ] },
	"plaza": { theme = "plaza", items = [
		["barrel", Vector2(-12, 2)], ["barrel", Vector2(-11.2, 2.8)],
		["vent", Vector2(9, 2)],
		["cover", Vector2(6, 7), { yaw = -0.1 }],
		["cargo", Vector2(-6, -8), { side = Vector3(-1, 0, 0) }] ] },
	"docks": { theme = "docks", items = [
		["cargo", Vector2(-6, 0), { side = Vector3(-1, 0, 0) }],
		["cargo", Vector2(5, 3), { side = Vector3(1, 0, 0) }],
		["barrel", Vector2(-10, -3)], ["barrel", Vector2(-9.2, -2.2)],
		["cover", Vector2(0, 6), { yaw = 0.0 }] ] },
	"terrace": { theme = "terrace", items = [
		["barrel", Vector2(-5, -6)], ["barrel", Vector2(-4.2, -5.2)],
		["vent", Vector2(7, -7)],
		["cover", Vector2(-1, 6), { yaw = 0.2 }] ] },
	"gardens": { theme = "gardens", items = [
		["sprinkler", Vector2(-7, 2)], ["sprinkler", Vector2(5, -2)],
		["vent", Vector2(1, -8)] ] },
	"yard_gate": { theme = "yard", items = [
		["magnet", Vector2(12, -2), { side = Vector3(0, 0, -1) }],
		["barrel", Vector2(-10, 3)], ["barrel", Vector2(-10.8, 2.2)],
		["vent", Vector2(5, -4)] ] },
	"yard_row": { theme = "yard", items = [
		["magnet", Vector2(0, 3), { side = Vector3(-1, 0, 0) }],
		["vent", Vector2(-6, -5)],
		["barrel", Vector2(6, 0)], ["barrel", Vector2(6.8, 0.8)],
		["cover", Vector2(-2, 11), { yaw = 0.0 }] ] },
	# Relay Pylon (Crew Chief): a live cable junction, a counterweight on a jib, cable-drum cover (pylon_kinds.gd)
	"mast_pylon": { theme = "pylon", items = [
		["junction", Vector2(-3.0, -1.0), { side = Vector3(-1, 0, 0) }],
		["counterweight", Vector2(2.0, 0.5), { side = Vector3(0, 0, -1) }],
		["cover", Vector2(0.5, 3.6), { yaw = 0.0 }] ] },
}
const FOOT := { barrel = 0.45, vent = 0.0, cover = 1.2, cargo = 1.0, magnet = 1.0, sprinkler = 0.3, junction = 0.6, counterweight = 1.0 }
const NEAR_R := 48.0          # hazards of a zone tick while Vesk is this close to the zone

var off := false
var log_on := false
var test_on := false
var root: Node3D
var zones := {}               # zone id -> { rect, y, items: [Hazard], wave }
var env_kills := 0
var placed := 0
var skipped := 0
var force_all := false        # tick every hazard (tests)
var _frames := 0
var _restore_t := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	off = args.has("--no-hazards")
	log_on = args.has("--hazard-log")
	test_on = args.has("--hazard-test")
	if off: set_physics_process(false); return
	Game.bot_killed.connect(_on_killed)
	Game.zone_entered.connect(_teach)

## First fight with hazards after the junkyard (which teaches the wrench): one card on what they are for,
## through the teaching director (systems/teach.gd), as the fight opens. Listed on the pause MOVES page after.
func _teach(id: String) -> void:
	if id == "junkyard" or not zones.has(id) or (zones[id].items as Array).is_empty() or test_on: return
	var T := preload("res://scripts/systems/teach.gd")
	if T.seen("hazards") or Game.hud == null or not Game.hud.has_method("toast"): return
	var show := func():
		Game.hud.toast("HAZARDS", "Fuel cans, steam grates and hanging crates fight for you: wrench or shoot one when bots crowd it.", Color(1.0, 0.7, 0.3), 5.5, "bolt")
		return 6.0
	T.request("hazards", show, { prio = 1, ttl = 20.0, fight_ok = true, dur = 6.0 })

func _physics_process(dt: float) -> void:
	_frames += 1
	if _frames == 4:
		if OS.get_cmdline_user_args().has("--hazard-map"): _map(); return
		if S447.ON and not test_on and not str(OS.get_cmdline_user_args()).contains("--hazard-shot="): _place_begin()      # spike447: the pieces go in a slice a frame (one frame: 14-17 ms)
		else: _place()
		if test_on: _run_test()
		for a in OS.get_cmdline_user_args(): if a.begins_with("--hazard-shot="): _shot(a.substr(14))
	if not _jobs447.is_empty():
		_place_more(Time.get_ticks_usec() + S447.SLICE_US)
		if not _jobs447.is_empty(): return      # (the fights' hazard logic starts once every piece is in, as before)
	if _frames < 5: return
	_tick(dt)

# ------------------------------------------------------------------ placement
func _place() -> void:
	var L: Node3D = Game.level
	if L == null or not ("zones" in L): return
	root = Node3D.new(); root.name = "Hazards"
	Game.main.add_child(root)
	var marks := _marks(L)
	for z in L.zones:
		if not LAYOUT.has(z.id): continue
		if z.id == "mast_pylon" and (OS.get_cmdline_user_args().has("--no-chief-kit") or OS.get_cmdline_user_args().has("--no-chief-hazards")): continue
		_place_set(z.id, z.rect, z.get("y", 0.0), LAYOUT[z.id], marks)
	# pieces on an island that is no fight zone's rect, keyed by their own id (level/areas/x_encounters.gd: volt
	# drums on Pier C, where the turbines' last squad lands); they never count as "in a fight", so a used-up one
	# comes back on the 15 s rule
	var extra: Dictionary = L.get_meta("hazard_extra", {})
	for id in extra:
		if not zones.has(id): _place_set(id, extra[id].rect, extra[id].y, extra[id], marks)
	if log_on: print("[hazards] placed %d, skipped %d" % [placed, skipped])
	if S447.CHECK: print("[spike447-check] hazards %s" % _layout447())

func _place_set(id: String, r: Rect2, y: float, spec: Dictionary, marks: Array) -> void:
	var entry := { rect = r, y = y, items = [], wave = 0 }
	zones[id] = entry
	var c := r.get_center()
	for it in spec.items: _place_item(id, entry, c, y, it, spec, marks)

## spike447: _place's work as a list of sets, done a few pieces a frame: the same sets and pieces in the same order,
## each fitted against the level (and the pieces already in) just before it goes in, as in one go
const S447 := preload("res://scripts/level/spike447/spike447.gd")
const A497 := preload("res://scripts/level/arena497/arena497.gd")     # arena497: a fixed number of pieces a frame, not a time limit
var _jobs447: Array = []     # [id, rect, y, spec] still to place
var _ji447 := 0              # the next piece of the first set
var _marks447: Array = []
func _place_begin() -> void:
	var L: Node3D = Game.level
	if L == null or not ("zones" in L): return
	root = Node3D.new(); root.name = "Hazards"
	Game.main.add_child(root)
	_marks447 = _marks(L)
	var ids := {}
	for z in L.zones:
		if not LAYOUT.has(z.id): continue
		if z.id == "mast_pylon" and (OS.get_cmdline_user_args().has("--no-chief-kit") or OS.get_cmdline_user_args().has("--no-chief-hazards")): continue
		_jobs447.append([z.id, z.rect, z.get("y", 0.0), LAYOUT[z.id]]); ids[z.id] = true
	var extra: Dictionary = L.get_meta("hazard_extra", {})
	for id in extra:
		if not ids.has(id): _jobs447.append([id, extra[id].rect, extra[id].y, extra[id]])
	_ji447 = 0
	if _jobs447.is_empty(): _placed447()

func _place_more(until: int) -> void:
	var n := 0
	while not _jobs447.is_empty():
		var j: Array = _jobs447[0]
		var id: String = j[0]; var r: Rect2 = j[1]; var y: float = j[2]; var spec: Dictionary = j[3]
		if _ji447 == 0: zones[id] = { rect = r, y = y, items = [], wave = 0 }
		var items: Array = spec.items
		while _ji447 < items.size():
			_place_item(id, zones[id], r.get_center(), y, items[_ji447], spec, _marks447)
			_ji447 += 1; n += 1
			if not A497.more(n, until) and _ji447 < items.size(): return
		_jobs447.pop_front(); _ji447 = 0
		if not A497.more(n, until) and not _jobs447.is_empty(): return
	_placed447()

func _placed447() -> void:
	_marks447 = []
	if log_on: print("[hazards] placed %d, skipped %d" % [placed, skipped])
	if S447.CHECK: print("[spike447-check] hazards %s" % _layout447())

## (--spike447-check: every piece's zone, kind and spot, to compare with a --no-spike447 run)
func _layout447() -> String:
	var out := PackedStringArray()
	for id in zones:
		for h in zones[id].items:
			var q: Vector3 = (h as Node3D).position
			out.append("%s %s %.5f %.5f %.5f %.4f" % [id, String((h as Node).name).trim_prefix("@").get_slice("@", 0), q.x, q.y, q.z, (h as Node3D).rotation.y])
	return "%d pieces, %d skipped, hash %d" % [out.size(), skipped, hash(out)]

func _place_item(id: String, entry: Dictionary, c: Vector2, y: float, it: Array, spec: Dictionary, marks: Array) -> void:
	var kind: String = it[0]
	var opt: Dictionary = it[2] if it.size() > 2 else {}
	var want := Vector3(c.x + it[1].x, y, c.y + it[1].y)
	var at := _fit(kind, want, y, marks, opt)
	if at == Vector3.INF:
		skipped += 1
		if log_on: print("[hazards] skipped %s in %s at %s" % [kind, id, want])
		return
	var h := _make(kind, opt)
	h.setup(self, id, spec.theme)
	h.position = at
	h.rotation.y = opt.get("yaw", 0.0)
	root.add_child(h)
	entry.items.append(h)
	placed += 1
	if log_on: print("[hazards] %s %s at %s%s" % [id, kind, at.snapped(Vector3(0.1, 0.1, 0.1)), "" if at.is_equal_approx(want) else " (nudged)"])

func _make(kind: String, opt: Dictionary) -> Node3D:
	var h: Node3D
	match kind:
		"barrel": h = Kinds.VoltBarrel.new()
		"vent": h = Kinds.SteamVent.new()
		"cover": h = Kinds.Cover.new()
		"cargo": h = Kinds.HangingCargo.new()
		"magnet": h = Kinds.MagnetCrane.new()
		"junction": h = PylonKinds.CableJunction.new()
		"counterweight": h = PylonKinds.Counterweight.new()
		_: h = Kinds.Sprinkler.new()
	if opt.has("side"): h.set("side", opt.side)
	h.name = "Hazard_" + kind
	return h

## spots other things need kept clear (story switches, gates, rail ends, hooks, checkpoints, pads, shops)
func _marks(L: Node3D) -> Array:
	var out: Array = []
	for c in L.checkpoints: out.append(c.pos)
	for b in L.bouncers: out.append(b.pos)
	for h in L.hooks: if is_instance_valid(h): out.append((h as Node3D).global_position)
	for g in L.gates.values(): if is_instance_valid(g): out.append((g as Node3D).global_position)
	for rl in L.rails:
		var cv: Curve3D = rl.curve
		if cv == null or cv.point_count == 0: continue
		var xf: Transform3D = (rl.path as Node3D).global_transform if rl.get("path") else Transform3D()
		out.append(xf * cv.get_point_position(0)); out.append(xf * cv.get_point_position(cv.point_count - 1))
	for z in L.zones:
		for s in z.get("switches", []): out.append(s.pos)
	for sp in L.get("shop_spots"): out.append(sp.pos)
	return out

func _fit(kind: String, want: Vector3, y: float, marks: Array, opt: Dictionary) -> Vector3:
	var tries: Array = [Vector2.ZERO]
	for ring in [0.8, 1.6, 2.5]:
		for k in 8: tries.append(Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * ring)
	for o in tries:
		var p := want + Vector3(o.x, 0, o.y)
		if _ok(kind, p, y, marks, opt): return p
	return Vector3.INF

func _ok(kind: String, p: Vector3, y: float, marks: Array, opt: Dictionary) -> bool:
	for m in marks:
		if Vector2((m as Vector3).x - p.x, (m as Vector3).z - p.z).length() < 2.5 and absf((m as Vector3).y - y) < 4.0: return false
	var foot: float = FOOT.get(kind, 0.5)
	# solid floor under the footprint at the zone height
	for o in [Vector2.ZERO, Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
		var q := p + Vector3(o.x, 0, o.y) * maxf(foot, 0.6)
		if not _floor(q, y): return false
	var space := Game.main.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	var size := Vector3(foot * 2.0 + 0.1, 1.8, foot * 2.0 + 0.1) if foot > 0.0 else Vector3(1.4, 1.8, 1.4)
	if kind == "cover": size = Vector3(2.5, 1.2, 0.9)
	shape.size = size
	var qp := PhysicsShapeQueryParameters3D.new(); qp.shape = shape; qp.collision_mask = 1
	qp.transform = Transform3D(Basis(Vector3.UP, opt.get("yaw", 0.0)), p + Vector3(0, 0.25 + size.y / 2, 0))
	if not space.intersect_shape(qp, 1).is_empty(): return false
	# a jib or crane post stands off to the side: it needs floor and room too
	if opt.has("side") and kind != "junction":     # (a junction's "side" is only where its cables run)
		var post: Vector3 = p + (opt.side as Vector3) * (3.2 if kind == "magnet" else 2.6)
		if not _floor(post, y): return false
		shape.size = Vector3(1.0, 3.0, 1.0)
		qp.transform = Transform3D(Basis(), post + Vector3(0, 1.8, 0))
		if not space.intersect_shape(qp, 1).is_empty(): return false
	return true

func _floor(p: Vector3, y: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 4.0, p.z), Vector3(p.x, y - 1.0, p.z)); q.collision_mask = 1
	var hit := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and absf(hit.position.y - y) < 0.3 and hit.normal.y > 0.85

# ------------------------------------------------------------------ running
func _tick(dt: float) -> void:
	if zones.is_empty(): return
	var s: Node = Game.story
	var cur: String = s.current_id() if s and s.has_method("current_id") else ""
	var active: bool = s != null and bool(s.get("active"))
	var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	_restore_t -= dt
	var restore := _restore_t <= 0.0
	if restore: _restore_t = 1.0
	for id in zones:
		var e: Dictionary = zones[id]
		var fight: bool = active and cur == id
		if fight:
			var w: int = int(s.get("wave"))
			# a set piece (HOLD THE GATE) sends its own waves and restarts on a failure: those count too
			var sp: Node = Game.main.get_node_or_null("Setpieces") if Game.main else null
			if sp and sp.has_method("running") and sp.running() and sp.run.zone.get("id", "") == id:
				w = int(sp.run.get("wave", 0)) + 100 * (int(sp.run.get("try", 0)) + 1)
			if w != e.wave:
				e.wave = w
				for h in e.items: h.reset()
				if log_on: print("[hazards] %s wave %d: reset" % [id, w])
		if not force_all and (e.rect as Rect2).grow(NEAR_R).has_point(Vector2(p.x, p.z)) == false: continue
		if not force_all and absf(p.y - float(e.y)) > 30.0: continue
		for h in e.items:
			h.tick(dt, fight)
			# outside a fight a used-up piece comes back after a while (when Vesk isn't right there)
			if restore and not fight and h.used_up() and float(h.get("gone_t")) > 15.0 and h.global_position.distance_to(p) > 8.0: h.reset()

## Damage from a hazard: tags the bot so a kill in the next moment counts as an environmental kill.
func hurt_bot(b: Node3D, amount: float, dir: Vector3, from: Node) -> void:
	if b == null or not is_instance_valid(b) or b.get("dead"): return
	b.set_meta("env_ms", preload("res://scripts/level/f939/f939.gd").ms())
	b.damage(amount, b.center(), dir)
	if log_on: print("[hazards] %s hit %s for %.1f%s" % [from.name if from else "?", b.name, amount, " (down)" if b.get("dead") else ""])

func _on_killed(bot: Node, pos: Vector3, _kind: String) -> void:
	_bot_burst_near(pos)
	if bot == null or not is_instance_valid(bot) or not bot.has_meta("env_ms"): return
	if preload("res://scripts/level/f939/f939.gd").ms() - int(bot.get_meta("env_ms")) > 1200: return
	bot.remove_meta("env_ms")
	env_kills += 1
	Game.combat_event.emit("env_kill", pos)   # systems/fight_reward.gd pays the ENVIRONMENTAL bonus
	if log_on: print("[hazards] env kill #%d" % env_kills)

## A barrel blast or a dropped crate shakes the pieces around it: barrels go up, barricades crack, vents pop.
func blast_wave(src: Node3D, at: Vector3, r: float) -> void:
	for h in get_tree().get_nodes_in_group("hazard"):
		if h == src or h.get("dead"): continue
		if (h as Node3D).global_position.distance_to(at) > r: continue
		if h is Kinds.VoltBarrel: h.ignite(0.22)
		elif h is Kinds.Cover: h.damage(3.0, (h as Node3D).global_position + Vector3(0, 0.6, 0), ((h as Node3D).global_position - at).normalized())
		elif h is Kinds.SteamVent and h.state == "idle": h.hiss(0.3)
		elif h.has_method("shock"): h.shock()

## a bot that blows up right beside a barrel sets it off (bots blunder into the hazards too)
func _bot_burst_near(pos: Vector3) -> void:
	for h in get_tree().get_nodes_in_group("hazard"):
		if h is Kinds.VoltBarrel and not h.get("dead") and (h as Node3D).global_position.distance_to(pos) < 1.7:
			h.ignite(0.5)

# ------------------------------------------------------------------ test
func _run_test() -> void:
	force_all = true
	var res := []
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	res.append(await _t_barrel())
	res.append(await _t_vent_bot())
	res.append(await _t_vent_player())
	res.append(await _t_cargo())
	res.append(await _t_magnet())
	res.append(await _t_sprinkler())
	res.append(await _t_cover())
	res.append(await _t_junction())
	res.append(_t_layout())
	var ok := res.filter(func(r): return r[1]).size()
	for r in res: print("[hazard-test] %s %s %s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])
	print("[hazard-test] %d/%d passed (placed %d, skipped %d, env kills %d)" % [ok, res.size(), placed, skipped, env_kills])
	get_tree().quit(0 if ok == res.size() else 1)

func _first(cls) -> Node3D:
	for id in zones:
		for h in zones[id].items:
			if is_instance_of(h, cls): return h
	return null

## a roller dropped at `pos`, held still until it has landed
func _bot_at(pos: Vector3, kind := "roller") -> Node3D:
	var b: Node3D = Game.main.spawn_bot(kind, pos, Rect2(pos.x - 6, pos.z - 6, 12, 12))
	for i in 120:
		await get_tree().physics_frame
		if not is_instance_valid(b): return null
		b.set("stun", 5.0)
		if i > 20 and b.is_on_floor(): break
	b.global_position = pos + Vector3(0, 0.05, 0); b.set("velocity", Vector3.ZERO)
	for i in 4: await get_tree().physics_frame
	return b

func _drop(b) -> void:
	if is_instance_valid(b) and not b.get("dead"):
		b.remove_meta("env_ms"); b.die(true)

func _wait(s: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s): return

func _park_player(at: Vector3) -> void:
	if Game.player:
		Game.player.global_position = at; Game.player.velocity = Vector3.ZERO
		if Game.combat: Game.combat.invuln = 99.0

func _t_barrel() -> Array:
	var h := _first(Kinds.VoltBarrel)
	if h == null: return ["barrel", false, "none placed"]
	_park_player(h.global_position + Vector3(9, 0.2, 0))
	var b := await _bot_at(h.global_position + Vector3(1.6, 0, 0))
	if b == null: return ["barrel", false, "no bot"]
	var k0 := env_kills; var n0 := Game.nuts()
	Game.combat.melee(h.global_position + Vector3(-1.5, 0, 0), Vector3(1, 0, 0))   # a wrench swing sets it off
	var lit: bool = h.state == "fuse"
	await _wait(1.6)
	var dead: bool = not is_instance_valid(b) or b.get("dead")
	var gone: bool = h.state == "gone"
	var partner := false
	for o in zones[h.zone_id].items:
		if o != h and o is Kinds.VoltBarrel and o.global_position.distance_to(h.global_position) < 2.0: partner = o.state == "gone"
	h.reset()
	await _wait(0.5)
	var back: bool = h.state == "idle"
	return ["barrel", lit and dead and gone and partner and back and env_kills > k0,
		"lit %s bot down %s chain %s respawn %s env %d nuts +%d" % [lit, dead, partner, back, env_kills - k0, Game.nuts() - n0]]

func _t_vent_bot() -> Array:
	var h := _first(Kinds.SteamVent)
	if h == null: return ["vent_bot", false, "none placed"]
	_park_player(h.global_position + Vector3(9, 0.2, 0))
	var b := await _bot_at(h.global_position)
	if b == null: return ["vent_bot", false, "no bot"]
	var y0 := b.global_position.y
	h.damage(1.0, h.center(), Vector3.DOWN)
	var top := y0
	for i in 90:
		await get_tree().physics_frame
		if not is_instance_valid(b): break
		top = maxf(top, b.global_position.y)
	var hp_ok: bool = not is_instance_valid(b) or b.get("dead") or float(b.get("hp")) < float(b.get("max_hp"))
	_drop(b)
	return ["vent_bot", top - y0 > 2.0 and hp_ok, "rose %.1f m, hurt %s" % [top - y0, hp_ok]]

func _t_vent_player() -> Array:
	var h := _first(Kinds.SteamVent)
	if h == null: return ["vent_player", false, "none placed"]
	await _wait(1.2)
	_park_player(h.global_position + Vector3(0, 0.3, 0))
	await _wait(0.4)
	var y0 := Game.player.global_position.y
	h.damage(1.0, h.center(), Vector3.DOWN)
	var top := y0
	for i in 90:
		await get_tree().physics_frame
		top = maxf(top, Game.player.global_position.y)
	return ["vent_player", top - y0 > 3.0, "rose %.1f m" % (top - y0)]

func _t_cargo() -> Array:
	var h := _first(Kinds.HangingCargo)
	if h == null: return ["cargo", false, "none placed"]
	_park_player(h.global_position + Vector3(0, 0.2, 9))
	var b := await _bot_at(h.global_position + Vector3(0.4, 0, 0))
	if b == null: return ["cargo", false, "no bot"]
	var k0 := env_kills
	# a bolt into the crate (the same path combat uses: the crate's hit box owner)
	var hit_owner: Node = null
	var space := Game.main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(h.center() + Vector3(0, 0, 6), h.center()); q.collision_mask = 4
	var r := space.intersect_ray(q)
	if r: hit_owner = Game.combat._target_of(r.collider)
	if hit_owner: Game.combat._hit(hit_owner, 1.0, r.position, Vector3(0, 0, -1), "arc_lancer")
	await _wait(1.2)
	var dead: bool = not is_instance_valid(b) or b.get("dead")
	var down: bool = h.state == "down"
	var solid: bool = h.solid_body.collision_layer == 1
	h.reset()
	await _wait(1.6)
	return ["cargo", hit_owner == h and dead and down and solid and h.state == "hang" and env_kills > k0,
		"bolt found it %s, bot flattened %s, cover %s, winched %s" % [hit_owner == h, dead, solid, h.state == "hang"]]

func _t_magnet() -> Array:
	var h := _first(Kinds.MagnetCrane)
	if h == null: return ["magnet", false, "none placed"]
	_park_player(h.global_position + Vector3(10, 0.2, 0))
	var side: Vector3 = h.side
	var perp := Vector3(-side.z, 0, side.x)
	var b1 := await _bot_at(h.global_position + perp * 3.5)
	var b2 := await _bot_at(h.global_position - perp * 3.0 - side * 1.5)
	if b1 == null or b2 == null: return ["magnet", false, "no bots"]
	var d0 := b1.global_position.distance_to(h.global_position)
	h.damage(1.0, h.center(), Vector3.ZERO)
	await _wait(1.5)
	var pulled: bool = not is_instance_valid(b1) or b1.get("dead") or b1.global_position.distance_to(h.global_position) < d0 - 1.5
	var hurt: bool = (not is_instance_valid(b2) or b2.get("dead") or float(b2.get("hp")) < float(b2.get("max_hp")))
	var cool: bool = h.state == "cool"
	for b in [b1, b2]: _drop(b)
	h.reset(); await _wait(0.8)
	return ["magnet", pulled and hurt and cool and h.state == "ready", "pulled %s hurt %s cooled %s ready again %s" % [pulled, hurt, cool, h.state == "ready"]]

func _t_sprinkler() -> Array:
	var h := _first(Kinds.Sprinkler)
	if h == null: return ["sprinkler", false, "none placed"]
	_park_player(h.global_position + Vector3(9, 0.2, 0))
	var b := await _bot_at(h.global_position + Vector3(2.5, 0, 0), "roller")
	if b == null: return ["sprinkler", false, "no bot"]
	h.damage(1.0, h.center(), Vector3.ZERO)
	await _wait(2.2)
	var zapped: bool = not is_instance_valid(b) or b.get("dead") or float(b.get("hp")) < float(b.get("max_hp"))
	_drop(b)
	return ["sprinkler", zapped, "shorted %s (state %s)" % [zapped, h.state]]

func _t_cover() -> Array:
	var h := _first(Kinds.Cover)
	if h == null: return ["cover", false, "none placed"]
	_park_player(h.global_position + Vector3(0, 0.2, 9))
	# a bot shot flying at it gets stopped and chips it
	var hp0: float = h.hp
	Game.combat.enemy_shot(h.global_position + Vector3(0, 0.6, -5), h.global_position + Vector3(0, 0.6, 0))
	await _wait(0.6)
	var chipped: bool = h.hp < hp0
	for i in 6: h.damage(1.0, h.center(), Vector3.FORWARD)
	var broke: bool = h.dead and h.bodies[0].collision_layer == 0
	h.reset()
	var back: bool = not h.dead and h.bodies[0].collision_layer != 0
	return ["cover", chipped and broke and back, "shot chipped it %s, broke %s, rebuilt %s" % [chipped, broke, back]]

func _t_junction() -> Array:
	var h := _first(PylonKinds.CableJunction)
	if h == null: return ["junction", false, "none placed"]
	_park_player(h.global_position + Vector3(0, 0.2, 7))
	var b := await _bot_at(h.global_position + Vector3(1.8, 0, 0.6))
	if b == null: return ["junction", false, "no bot"]
	var hp0: float = b.get("hp")
	Game.combat.melee(h.global_position + Vector3(-1.5, 0, 0), Vector3(1, 0, 0))   # a wrench swing trips it
	var tripped: bool = h.state == "over"
	await _wait(1.3)
	var zapped: bool = not is_instance_valid(b) or b.get("dead") or float(b.get("hp")) < hp0
	var cool: bool = h.state == "cool"
	_drop(b)
	h.reset(); await _wait(0.9)
	return ["junction", tripped and zapped and cool and h.state == "ready", "tripped %s zapped %s cooled %s ready again %s" % [tripped, zapped, cool, h.state == "ready"]]

func _t_layout() -> Array:
	var per := []
	var ok := true
	for id in LAYOUT:
		var n: int = zones[id].items.size() if zones.has(id) else 0
		per.append("%s %d" % [id, n])
		if n < 2: ok = false
	return ["layout", ok and skipped == 0, ", ".join(per)]

# ------------------------------------------------------------------ screenshot
func _shot(arg: String) -> void:
	var parts := arg.split(":")
	var id := parts[0]; var file := parts[1] if parts.size() > 1 else "hazards_%s.png" % id
	if not zones.has(id): print("[hazards] no zone ", id); get_tree().quit(1); return
	force_all = true
	var e: Dictionary = zones[id]
	var c := (e.rect as Rect2).get_center()
	var y: float = e.y
	var cam := Camera3D.new(); cam.fov = 55; Game.main.add_child(cam)
	var far := maxf((e.rect as Rect2).size.x, (e.rect as Rect2).size.y)
	cam.global_position = Vector3(c.x, y + far * 0.55, c.y + far * 0.75)
	cam.look_at(Vector3(c.x, y, c.y - 1.0))
	cam.current = true
	_park_player(Vector3(c.x, y + 0.3, c.y + 4))
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	# a couple of bots for scale, then set something off
	var pieces: Array = e.items
	for h in pieces:
		if h is Kinds.SteamVent or h is Kinds.Sprinkler or h is Kinds.MagnetCrane: h.damage(1.0, h.center(), Vector3.ZERO)
	var fused := false
	for h in pieces:
		if h is Kinds.VoltBarrel and not fused: h.ignite(3.0); fused = true
	for i in 3: Game.main.spawn_bot("roller", Vector3(c.x + randf_range(-5, 5), y, c.y + randf_range(-4, 4)), e.rect)
	for i in 50:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("[hazards] shot saved ", file)
	get_tree().quit()

# ------------------------------------------------------------------ map tool
## ASCII floor maps of the fight zones: '.' floor at the zone height, 'o' low clutter, '#' tall, ' ' void;
## letters: S switch, G gate, R rail end, H hook, C checkpoint, B bounce pad, $ shop, c crate, * hazard.
func _map() -> void:
	var L: Node3D = Game.level
	var space := L.get_world_3d().direct_space_state
	for z in L.zones:
		if not z.has("waves"): continue
		var r: Rect2 = z.rect; var y: float = z.get("y", 0.0)
		print("== ", z.id, " rect ", r, " centre ", r.get_center(), " y ", y)
		var marks := {}
		var mk := func(p: Vector3, ch: String) -> void:
			marks[Vector2i(floori(p.x), floori(p.z))] = ch
		for s in L.get("crate_spots"): mk.call(s, "c")
		for c in L.checkpoints: mk.call(c.pos, "C")
		for b in L.bouncers: mk.call(b.pos, "B")
		for h in L.hooks: mk.call(h.global_position, "H")
		for g in L.gates.values(): if is_instance_valid(g): mk.call(g.global_position, "G")
		for rl in L.rails:
			var cv: Curve3D = rl.curve
			var xf: Transform3D = (rl.path as Node3D).global_transform
			mk.call(xf * cv.get_point_position(0), "R"); mk.call(xf * cv.get_point_position(cv.point_count - 1), "R")
		for z2 in L.zones:
			for s in z2.get("switches", []): mk.call(s.pos, "S")
		for sp in L.get("shop_spots"): mk.call(sp.pos, "$")
		if LAYOUT.has(z.id):
			var c0 := r.get_center()
			for it in LAYOUT[z.id].items: mk.call(Vector3(c0.x + it[1].x, y, c0.y + it[1].y), "*")
		for zz in range(floori(r.position.y) - 2, ceili(r.end.y) + 2):
			var line := "%5d " % zz
			for xx in range(floori(r.position.x) - 2, ceili(r.end.x) + 2):
				var key := Vector2i(xx, zz)
				if marks.has(key): line += marks[key]; continue
				var p := Vector3(xx + 0.5, y, zz + 0.5)
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 7, 0), p - Vector3(0, 1.5, 0)); q.collision_mask = 1
				var hit := space.intersect_ray(q)
				if hit.is_empty(): line += " "; continue
				var dy: float = hit.position.y - y
				if absf(dy) < 0.3: line += "."
				elif dy > 0 and dy < 1.5: line += "o"
				else: line += "#"
			print(line)
		var hdr := "      "
		for xx in range(floori(r.position.x) - 2, ceili(r.end.x) + 2): hdr += str(posmod(xx, 10))
		print(hdr, "   x from ", floori(r.position.x) - 2)
	get_tree().quit()
