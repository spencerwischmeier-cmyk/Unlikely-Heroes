extends Node
## The Tune-Up Bench (2026-12-09, Spencer: "purchase weapon upgrades at gizmart that are dependent on weapon level and
## the special currency"). Every weapon has 4 mod slots. Its level opens them (V2, V3, V4, V5) and each mod is bought
## with CHROME NIBS, a rare second currency, at every Gizmart kiosk under a "TUNE-UP BENCH" header. A fitted mod can
## be switched off and on again at the bench for free. Sprockets still buy weapons and Vesk's kit.
##   Arc Lancer     COOL COILS (heat x0.75)  BOUNCE BOLTS (ricochet once)  COLD START (first shot from cold x3)  TWIN LANCE
##   Scatter Bloom  CHOKE COLLAR (tighter, longer)  THORNY PETALS (+1 pierce)  LONG PUNCH (reach x1.5, 6 bots)  BOUQUET
##   Thump Lobber   LONG LOB (+20% throw)  EXTRA BOUNCE (+1 bounce, +15% blast)  HOMING FUSE (bombs drift to bots)  MOTHER THUMP
##   Seeker Hive    QUICK HATCH (locks x2 faster)  STINGERS (drones x1.25)  GUARD BEES (2 bees block shots)  RE-HATCH
## combat.gd asks Tune.on(id) where each mod bites; the Guard Bees live here.
## Chrome Nibs on Skyharbor (no level files touched: it listens to Game signals): 1 per secret cache, 2 per Gripe,
## 1 per side job gold run (its Lucky Washer), 2 for the Crane Bot. About 13 in a thorough run, ~10 before the boss.
## Saved in Game.data.nibs and Game.data.mods = { mod id: true (on) / false (off) }. New Game clears both.
## Flags: `--no-tuneup` (no bench rows, no nibs, no mod effects even if owned), `--nibs=<n>` (start with n nibs),
## `--all-mods` (own and switch on every mod), `--mod=<id>` (own just that one), `--tuneup-test` (headless: buys
## through the shop, gates, toggles, pays nibs and checks each mod's effect, then quits; use with --no-title --no-cutscenes).

const MODS := {
	"lancer_cool": { weapon = "arc_lancer", lv = 2, price = 2, name = "COOL COILS",
		desc = "Copper coils from a Skyharbor fridge. Heat builds 25% slower, so you fire longer before the vent." },
	"lancer_bounce": { weapon = "arc_lancer", lv = 3, price = 3, name = "BOUNCE BOLTS",
		desc = "Springy bolt tips. A bolt that hits a wall ricochets once and keeps looking for bots." },
	"lancer_cold": { weapon = "arc_lancer", lv = 4, price = 5, name = "COLD START",
		desc = "The first bolt from a fully cool barrel hits three times as hard. Patience pays." },
	"lancer_twin": { weapon = "arc_lancer", lv = 5, price = 8, name = "TWIN LANCE",
		desc = "Signature mod. Vent Lance fires two piercing lances in a V." },
	"bloom_choke": { weapon = "scatter_bloom", lv = 2, price = 2, name = "CHOKE COLLAR",
		desc = "A collar on the muzzle. Tighter bloom, longer reach. Less shotgun, more shot." },
	"bloom_thorn": { weapon = "scatter_bloom", lv = 3, price = 3, name = "THORNY PETALS",
		desc = "Sharper petals. Every pellet goes through one more bot." },
	"bloom_reach": { weapon = "scatter_bloom", lv = 4, price = 5, name = "LONG PUNCH",
		desc = "Petal Punch reaches 50% further and shoves up to six bots at once." },
	"bloom_bouquet": { weapon = "scatter_bloom", lv = 5, price = 8, name = "BOUQUET",
		desc = "Signature mod. Every bot you Petal Punch bursts a ring of petals into its friends." },
	"lobber_long": { weapon = "thump_lobber", lv = 2, price = 2, name = "LONG LOB",
		desc = "A stiffer spring. Thump-bombs fly 20% further." },
	"lobber_bounce": { weapon = "thump_lobber", lv = 3, price = 3, name = "EXTRA BOUNCE",
		desc = "Rubber shells. One more bounce and a 15% bigger thump." },
	"lobber_homing": { weapon = "thump_lobber", lv = 4, price = 5, name = "HOMING FUSE",
		desc = "A nosy little fuse. Bombs drift toward the nearest bot on the way down." },
	"lobber_mother": { weapon = "thump_lobber", lv = 5, price = 8, name = "MOTHER THUMP",
		desc = "Signature mod. An Airburst rains four bomblets on whatever is underneath." },
	"hive_quick": { weapon = "seeker_hive", lv = 2, price = 2, name = "QUICK HATCH",
		desc = "Faster drone brains. Hive Lock paints targets twice as fast." },
	"hive_sting": { weapon = "seeker_hive", lv = 3, price = 3, name = "STINGERS",
		desc = "Pointier drones. Each one hits 25% harder." },
	"hive_guard": { weapon = "seeker_hive", lv = 4, price = 5, name = "GUARD BEES",
		desc = "Two drones orbit you and each swats one enemy shot, then rebuilds for a few seconds." },
	"hive_rehatch": { weapon = "seeker_hive", lv = 5, price = 8, name = "RE-HATCH",
		desc = "Signature mod. A bot a drone finishes off releases a fresh drone." },
}
## each weapon's mods in slot order
const BOARD := {
	"arc_lancer": ["lancer_cool", "lancer_bounce", "lancer_cold", "lancer_twin"],
	"scatter_bloom": ["bloom_choke", "bloom_thorn", "bloom_reach", "bloom_bouquet"],
	"thump_lobber": ["lobber_long", "lobber_bounce", "lobber_homing", "lobber_mother"],
	"seeker_hive": ["hive_quick", "hive_sting", "hive_guard", "hive_rehatch"],
}
const NIB_COLOR := Color(0.78, 0.9, 1.0)
const BOSS_NIBS := 2
const GRIPE_NIBS := 2
const GUARD_REBUILD := 4.0
const GUARD_REACH := 2.2

static func is_off() -> bool:
	return OS.get_cmdline_user_args().has("--no-tuneup")

# ---------------------------------------------------------------- nibs
static func nibs() -> int:
	return int(Game.data.get("nibs", 0))

static func add_nibs(n: int) -> void:
	Game.data["nibs"] = maxi(0, nibs() + n)

static func spend_nibs(n: int) -> bool:
	if nibs() < n: return false
	add_nibs(-n); return true

# ---------------------------------------------------------------- mods
static func _mods() -> Dictionary:
	var m = Game.data.get("mods", null)
	if not (m is Dictionary):
		m = {}; Game.data["mods"] = m
	return m

static func owned(id: String) -> bool:
	return _mods().has(id)

## Owned, switched on at the bench, and the bench isn't switched off.
static func on(id: String) -> bool:
	if is_off(): return false
	var m = Game.data.get("mods", null)
	return m is Dictionary and m.get(id, false) == true

## The weapon's level has opened this mod's slot.
static func slot_open(id: String) -> bool:
	var it: Dictionary = MODS[id]
	if Game.combat == null or not Game.combat.has_method("level"): return false
	if not Game.combat.wdata.has(it.weapon): return false
	return Game.combat.level(it.weapon) >= int(it.lv)

static func buy(id: String) -> bool:
	if owned(id) or not slot_open(id): return false
	if not spend_nibs(int(MODS[id].price)): return false
	_mods()[id] = true
	Game.save()
	return true

## Bench switch for a fitted mod. Returns the new state.
static func toggle(id: String) -> bool:
	if not owned(id): return false
	var m := _mods()
	m[id] = not bool(m[id])
	Game.save()
	return m[id]

## Which mod rows a kiosk lists: for each weapon Vesk owns, every mod whose slot is open plus the next one (shown
## locked, as a goal).
static func bench_ids() -> Array:
	var out: Array = []
	if is_off() or Game.combat == null: return out
	for w in BOARD:
		if not Game.has(w): continue
		for id in BOARD[w]:
			out.append(id)
			if not slot_open(id): break
	return out

# ---------------------------------------------------------------- node: nib sources, Guard Bees, debug flags, test
var _bees: Array = []          # { node: MeshInstance3D, cd: float }
var _bee_mat: StandardMaterial3D
var _t := 0.0
var blocked := 0               # shots the Guard Bees swatted (the test reads it)

func _ready() -> void:
	if is_off(): set_physics_process(false); return
	Game.collectible_found.connect(_on_found)
	Game.boss_defeated.connect(func(_n): _pay(BOSS_NIBS, "Crane Bot scrap"))
	_debug_flags.call_deferred()
	if OS.get_cmdline_user_args().has("--tuneup-test"): _test.call_deferred()

func _debug_flags() -> void:
	await get_tree().create_timer(0.3).timeout   # after the level start has set up (or reset) Game.data
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nibs="): Game.data["nibs"] = int(a.substr(7))
		elif a.begins_with("--mod=") and MODS.has(a.substr(6)): _mods()[a.substr(6)] = true
		elif a == "--all-mods":
			for id in MODS: _mods()[id] = true

func _on_found(kind: String, id: String) -> void:
	match kind:
		"cache": if id.begins_with("sec_"): _pay(1, "Secret stash")
		"gripe": _pay(GRIPE_NIBS, "Gripe settled")
		"washer": if id.begins_with("job_"): _pay(1, "Side job gold")

func _pay(n: int, why: String) -> void:
	add_nibs(n)
	Game.save()
	var p: Vector3 = Game.player.global_position + Vector3(0, 1.4, 0) if Game.player else Vector3.ZERO
	if Game.player:
		FX.sparks(p, NIB_COLOR, 18, 5.0); FX.ring(p - Vector3(0, 1.2, 0), NIB_COLOR, 0.5)
	Snd.play("nib_pickup", -2, 0.0, 0.0)
	if Game.hud and Game.hud.has_method("_refresh_collect"):
		Game.hud._refresh_collect(); Game.hud.set("collect_pop", 1.0); Game.hud.set("wallet_idle", 0.0)
	if Game.hud and Game.hud.has_method("toast"):
		Game.hud.toast("+%d CHROME NIB%s" % [n, "" if n == 1 else "S"], "%s. Spend nibs on weapon mods at Gizmart's Tune-Up Bench." % why, NIB_COLOR, 4.0, "nib")

func _physics_process(dt: float) -> void:
	_t += dt
	var want := on("hive_guard") and Game.player != null and Game.has("seeker_hive")
	if not want:
		if not _bees.is_empty():
			for b in _bees: b.node.queue_free()
			_bees.clear()
		return
	if _bees.is_empty(): _make_bees()
	var c: Vector3 = Game.player.global_position + Vector3(0, 1.25, 0)
	for i in _bees.size():
		var b: Dictionary = _bees[i]
		b.cd = maxf(0.0, b.cd - dt)
		var a := _t * 3.2 + i * PI
		var pos := c + Vector3(cos(a) * 0.95, sin(_t * 5.0 + i) * 0.12, sin(a) * 0.95)
		b.node.global_position = pos
		b.node.visible = b.cd <= 0.0
		var s := 1.0 if b.cd <= 0.0 else 0.0
		b.node.scale = b.node.scale.lerp(Vector3.ONE * s, 1.0 - exp(-10.0 * dt))
	# swat: a ready bee takes the nearest enemy shot coming within reach
	var shots: Array = Game.combat.shots if Game.combat else []
	for k in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[k]
		if s.get("reflected", false) or not is_instance_valid(s.node): continue
		var sp: Vector3 = s.node.global_position
		if sp.distance_to(c) > GUARD_REACH: continue
		var bee: Dictionary = {}
		for b in _bees: if b.cd <= 0.0: bee = b; break
		if bee.is_empty(): break
		bee.cd = GUARD_REBUILD
		FX.sparks(sp, Color(1.0, 0.85, 0.3), 14, 5.0); FX.ring(sp, Color(1.0, 0.8, 0.3), 0.35)
		Snd.at("bolt_hit", sp, -2, 0.1, 0.0)
		s.node.queue_free(); shots.remove_at(k)
		blocked += 1
		if Game.combat.has_method("float_text"): Game.combat.float_text(sp + Vector3(0, 0.4, 0), "SWAT!", Color(1.0, 0.85, 0.3), 34)

func _make_bees() -> void:
	if _bee_mat == null:
		_bee_mat = StandardMaterial3D.new(); _bee_mat.albedo_color = Color(1.0, 0.8, 0.25)
		_bee_mat.emission_enabled = true; _bee_mat.emission = Color(1.0, 0.7, 0.2); _bee_mat.emission_energy_multiplier = 2.5
	for i in 2:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new(); pm.size = Vector3(0.16, 0.26, 0.16); mi.mesh = pm
		mi.material_override = _bee_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if Game.main: Game.main.add_child(mi)
		else: add_child(mi)
		_bees.append({ node = mi, cd = 0.0 })

# ---------------------------------------------------------------- headless test
func _check(ok: bool, what: String, fails: Array) -> void:
	print("[tuneup-test] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok: fails.append(what)

func _test() -> void:
	await get_tree().create_timer(3.0).timeout
	var fails: Array = []
	var c = Game.combat
	for w in BOARD: Game.unlock(w)
	Game.data.erase("mods")   # a real save from before the bench has no "mods" key
	Game.data["nibs"] = 0
	# gates: V1 opens nothing, the shop lists the first mod of each weapon as locked
	for w in BOARD: c.wdata[w].xp = 0
	_check(not slot_open("lancer_cool"), "V1 keeps slot 1 shut", fails)
	_check(bench_ids().size() == 4, "bench lists one locked goal per weapon at V1 (%d)" % bench_ids().size(), fails)
	c.wdata["arc_lancer"].xp = c.XP_STEPS[0]
	_check(slot_open("lancer_cool") and not slot_open("lancer_bounce"), "V2 opens slot 1 only", fails)
	_check(not buy("lancer_cool"), "no nibs, no sale", fails)
	# nibs from the level's finds
	Game.collectible_found.emit("cache", "sec_test")
	Game.collectible_found.emit("gripe", "test")
	Game.collectible_found.emit("washer", "job_test")
	Game.collectible_found.emit("washer", "plain_test")
	_check(nibs() == 4, "secret 1 + gripe 2 + side job gold 1 = 4 nibs (%d)" % nibs(), fails)
	_check(buy("lancer_cool") and nibs() == 2 and on("lancer_cool"), "buy Cool Coils for 2", fails)
	_check(not buy("lancer_bounce"), "V3 slot stays shut at V2", fails)
	_check(not toggle("lancer_cool") and not on("lancer_cool") and toggle("lancer_cool"), "bench switch off and on", fails)
	# through the shop UI (gizmart.gd's buy path)
	var giz := get_parent().get_node_or_null("Gizmart")
	if giz and giz.kiosks.size() > 0:
		c.wdata["scatter_bloom"].xp = c.XP_STEPS[0]
		giz._open(0, false)
		var listed: bool = giz.rows.any(func(r): return r.id == "bloom_choke")
		_check(listed, "kiosk lists the Choke Collar row", fails)
		giz._buy("bloom_choke")
		_check(on("bloom_choke") and nibs() == 0, "bought through the kiosk", fails)
		giz._close()
	else: _check(false, "no Gizmart kiosk to test", fails)
	# effects: every weapon at V5, every mod on
	for w in BOARD: c.wdata[w].xp = c.XP_STEPS[3]
	for id in MODS: _mods()[id] = true
	var p: Vector3 = Game.player.global_position + Vector3(0, 1.2, 0)
	var fwd := Vector3(0, 0, -1)
	# Cool Coils + Cold Start
	c.heat = 0.0; c.overheated = false; c.cool = 0.0; c.current = "arc_lancer"
	var n0: int = c.bolts.size()
	c._fire_lancer(p, fwd)
	var b: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(absf(c.heat - (0.03 - 0.003 * 4) * 0.75) < 0.0005, "Cool Coils heat x0.75 (%.4f)" % c.heat, fails)
	_check(b.dmg > 3.0 and b.get("bounce", 0) == 1, "Cold Start x3 (%.2f) and Bounce Bolts armed" % b.dmg, fails)
	c.cool = 0.0
	c._fire_lancer(p, fwd)
	_check(c.bolts[c.bolts.size() - 1].dmg < 2.0, "only the first bolt from cold is boosted", fails)
	# Twin Lance
	n0 = c.bolts.size(); c.heat = 0.8; c._fire_vent(p, fwd)
	_check(c.bolts.size() - n0 == 2, "Twin Lance fires 2 lances (%d)" % (c.bolts.size() - n0), fails)
	# Scatter: Thorny Petals pierce, Choke Collar spread
	n0 = c.bolts.size(); c._fire_scatter(p, fwd)
	var pel: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(int(pel.get("pierce", 0)) == 2, "Thorny Petals +1 pierce at V5 (%d)" % int(pel.get("pierce", 0)), fails)
	# Lobber: Extra Bounce + Homing Fuse flags, Mother Thump bomblets
	c._spawn_bomb(p, Vector3(0, 5, -8), 5, false)
	var bm: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(int(bm.bounces) == 2 and bm.get("home", false), "Extra Bounce (2 bounces) and Homing Fuse", fails)
	bm.life = 1.0
	n0 = c.bolts.size()
	var smalls_before: int = c.bolts.filter(func(x): return x.kind == "bomb" and x.small).size()
	c._airburst()
	var smalls_after: int = c.bolts.filter(func(x): return x.kind == "bomb" and x.small).size()
	_check(smalls_after - smalls_before >= 4, "Mother Thump drops 4+ bomblets (%d)" % (smalls_after - smalls_before), fails)
	# Hive: Stingers
	c.wdata["seeker_hive"].ammo = 50
	n0 = c.bolts.size(); c._fire_seeker(p, fwd)
	var dr: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(absf(dr.dmg - (1.3 + 0.15 * 4) * 1.25) < 0.05, "Stingers x1.25 (%.2f)" % dr.dmg, fails)
	# Guard Bees swat a shot aimed at Vesk
	await get_tree().physics_frame; await get_tree().physics_frame
	var hp: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	c.enemy_shot(hp + Vector3(0, 0, -6), hp)
	for i in 40: await get_tree().physics_frame
	_check(blocked >= 1, "Guard Bees swat a shot (%d)" % blocked, fails)
	# --no-tuneup leaves owned mods inert (static check only: the flag is read at call time)
	print("[tuneup-test] %s (%d failed)" % ["ALL PASS" if fails.is_empty() else "FAILED", fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
