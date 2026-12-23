extends Node
## The Tune-Up Bench (2026-12-09, Spencer: "purchase weapon upgrades at gizmart that are dependent on weapon level and
## the special currency"; then "make it like a tree, pick a path ... to one of three potential V5 Slot 4 Upgrades that
## help shape how the Evolution plays"). Each weapon has a TREE: one first upgrade (V2), then three paths of
## V3 / V4 / V5 parts; buying a V3 part picks the path and closes the other two. Each path's V5 part is an
## EVOLUTION FINISHER that changes how the evolved weapon plays. Weapon level opens each slot; parts cost
## CHROME NIBS (2/3/5/8, 18 for a whole path). Re-tool (retool()) drops the path for its nibs back minus 2.
## A fitted part can be switched off and on for free. The screen is ui/bench_screen.gd, opened from a Gizmart row.
## combat.gd asks Tune.on(id) where each mod bites; the Guard Bees live here.
## Chrome Nibs on Skyharbor (no level files touched: it listens to Game signals): 1 per secret cache, 2 per Gripe,
## 1 per side job gold run (its Lucky Washer), 2 for the Crane Bot. About 13 in a thorough run, ~10 before the boss.
## Saved in Game.data.nibs and Game.data.mods = { mod id: true (on) / false (off) }. New Game clears both.
## Flags: `--no-tuneup` (no bench rows, no nibs, no mod effects even if owned), `--nibs=<n>` (start with n nibs),
## `--all-mods` (own and switch on every mod, every path at once), `--mod=<id>` (own just that one),
## `--mod-path=<weapon>:<1-3>` (own a weapon's whole path), `--wxp=<weapon>:<level>`, `--tuneup-test` (headless: buys
## through the shop, gates, toggles, pays nibs and checks each mod's effect, then quits; use with --no-title --no-cutscenes).

## Each mod: weapon, lv (slot level), price (nibs), path (0 = the weapon's first upgrade, 1-3 = a branch),
## name, desc. A path's V5 mod is its EVOLUTION FINISHER (fin = true): it changes how the evolved weapon plays.
const MODS := {
	# ---- Arc Lancer (evolves into ARC STORM)
	"lancer_cool": { weapon = "arc_lancer", lv = 2, price = 2, path = 0, name = "COOL COILS",
		desc = "Copper coils from a Skyharbor fridge. Heat builds 25% slower, so you fire longer before it overheats." },
	"lancer_bounce": { weapon = "arc_lancer", lv = 3, price = 3, path = 1, name = "BOUNCE BOLTS",
		desc = "Springy bolt tips. A bolt that hits a wall ricochets once and keeps looking for bots." },
	"lancer_cling": { weapon = "arc_lancer", lv = 4, price = 5, path = 1, name = "STATIC CLING",
		desc = "Bots you zap stay charged for 2 seconds and take 20% more damage from everything." },
	"lancer_thunder": { weapon = "arc_lancer", lv = 5, price = 8, path = 1, fin = true, name = "THUNDERHEAD",
		desc = "Evolution finisher. Arc Storm's lightning jumps to every bot nearby, and each hop hits harder than the last." },
	"lancer_cold": { weapon = "arc_lancer", lv = 3, price = 3, path = 2, name = "COLD START",
		desc = "The first bolt from a fully cool barrel hits three times as hard. Patience pays." },
	"lancer_lens": { weapon = "arc_lancer", lv = 4, price = 5, path = 2, name = "FOCUS LENS",
		desc = "Bolts fly 40% faster and hit 25% harder on bots more than 15 m away." },
	"lancer_rail": { weapon = "arc_lancer", lv = 5, price = 8, path = 2, fin = true, name = "SKY RAIL",
		desc = "Evolution finisher. Build heat, let go, and Vent Lance fires a rail of lightning through every bot in a line." },
	"lancer_hot": { weapon = "arc_lancer", lv = 3, price = 3, path = 3, name = "HOT HANDS",
		desc = "Bolts fired with the barrel past half heat hit 30% harder." },
	"lancer_twin": { weapon = "arc_lancer", lv = 4, price = 5, path = 3, name = "TWIN LANCE",
		desc = "Vent Lance fires two piercing lances in a V." },
	"lancer_melt": { weapon = "arc_lancer", lv = 5, price = 8, path = 3, fin = true, name = "MELTDOWN",
		desc = "Evolution finisher. Arc Storm never overheats: at full heat it bursts in a lightning nova that knocks bots flat and cools right down." },
	# ---- Scatter Bloom (evolves into FULL BLOOM)
	"bloom_thorn": { weapon = "scatter_bloom", lv = 2, price = 2, path = 0, name = "THORNY PETALS",
		desc = "Sharper petals. Every pellet goes through one more bot." },
	"bloom_wide": { weapon = "scatter_bloom", lv = 3, price = 3, path = 1, name = "WIDE PETALS",
		desc = "A wider flower and two more petals a shot. Made for crowds." },
	"bloom_pollen": { weapon = "scatter_bloom", lv = 4, price = 5, path = 1, name = "POLLEN PUFF",
		desc = "A bot that takes three petals from one shot sneezes and freezes for a moment." },
	"bloom_bramble": { weapon = "scatter_bloom", lv = 5, price = 8, path = 1, fin = true, name = "BRAMBLE PATCH",
		desc = "Evolution finisher. Full Bloom petals that miss take root as thorn patches for 3 s that stall and nick bots." },
	"bloom_choke": { weapon = "scatter_bloom", lv = 3, price = 3, path = 2, name = "CHOKE COLLAR",
		desc = "A collar on the muzzle. Tighter bloom, longer reach. Less shotgun, more shot." },
	"bloom_slug": { weapon = "scatter_bloom", lv = 4, price = 5, path = 2, name = "SEED SLUG",
		desc = "Every fourth shot also fires a heavy seed slug that punches through a bot." },
	"bloom_sunflower": { weapon = "scatter_bloom", lv = 5, price = 8, path = 2, fin = true, name = "SUNFLOWER SLUG",
		desc = "Evolution finisher. Full Bloom fires one spinning seed that bursts into all its petals at the first bot it hits." },
	"bloom_reach": { weapon = "scatter_bloom", lv = 3, price = 3, path = 3, name = "LONG PUNCH",
		desc = "Petal Punch reaches 50% further and shoves up to six bots at once." },
	"bloom_reload": { weapon = "scatter_bloom", lv = 4, price = 5, path = 3, name = "PUNCH RELOAD",
		desc = "Every bot you Petal Punch pops a shell back into the Bloom." },
	"bloom_bouquet": { weapon = "scatter_bloom", lv = 5, price = 8, path = 3, fin = true, name = "BOUQUET",
		desc = "Evolution finisher. Every bot you Petal Punch bursts in a ring of petals that hits its friends." },
	# ---- Thump Lobber (evolves into THUMP CLUSTER)
	"lobber_long": { weapon = "thump_lobber", lv = 2, price = 2, path = 0, name = "LONG LOB",
		desc = "A stiffer spring. Thump-bombs fly 20% further." },
	"lobber_bounce": { weapon = "thump_lobber", lv = 3, price = 3, path = 1, name = "EXTRA BOUNCE",
		desc = "Rubber shells. One more bounce and a 15% bigger thump." },
	"lobber_super": { weapon = "thump_lobber", lv = 4, price = 5, path = 1, name = "SUPER BALL",
		desc = "Every bounce sets off a little thump of its own." },
	"lobber_pinball": { weapon = "thump_lobber", lv = 5, price = 8, path = 1, fin = true, name = "PINBALL PARTY",
		desc = "Evolution finisher. Thump Cluster's bomblets bounce three times and thump on every bounce." },
	"lobber_homing": { weapon = "thump_lobber", lv = 3, price = 3, path = 2, name = "HOMING FUSE",
		desc = "A nosy little fuse. Bombs drift toward the nearest bot on the way down." },
	"lobber_sticky": { weapon = "thump_lobber", lv = 4, price = 5, path = 2, name = "STICKY SHELL",
		desc = "A bomb that hits a bot sticks to it and goes off a moment later, 30% harder." },
	"lobber_tracker": { weapon = "thump_lobber", lv = 5, price = 8, path = 2, fin = true, name = "TRACKER POPS",
		desc = "Evolution finisher. Each Thump Cluster bomblet picks its own bot and chases it down." },
	"lobber_heavy": { weapon = "thump_lobber", lv = 3, price = 3, path = 3, name = "HEAVY SHELL",
		desc = "A fatter bomb: 30% wider and 20% harder, a little slower to reload." },
	"lobber_mother": { weapon = "thump_lobber", lv = 4, price = 5, path = 3, name = "MOTHER THUMP",
		desc = "An Airburst rains four bomblets on whatever is underneath." },
	"lobber_mega": { weapon = "thump_lobber", lv = 5, price = 8, path = 3, fin = true, name = "MEGA THUMP",
		desc = "Evolution finisher. No bomblets: Thump Cluster fuses into one huge bomb with a shockwave. Slow reload." },
	# ---- Seeker Hive (evolves into QUEEN HIVE)
	"hive_quick": { weapon = "seeker_hive", lv = 2, price = 2, path = 0, name = "QUICK HATCH",
		desc = "Faster drone brains. Hive Lock paints targets twice as fast." },
	"hive_brood": { weapon = "seeker_hive", lv = 3, price = 3, path = 1, name = "BIGGER BROOD",
		desc = "Two more drones in every volley." },
	"hive_rehatch": { weapon = "seeker_hive", lv = 4, price = 5, path = 1, name = "RE-HATCH",
		desc = "A bot a drone finishes off releases a fresh drone." },
	"hive_endless": { weapon = "seeker_hive", lv = 5, price = 8, path = 1, fin = true, name = "ENDLESS BROOD",
		desc = "Evolution finisher. Queen Hive drones don't burn out while bots are near, and every kill hatches more, up to 12." },
	"hive_guard": { weapon = "seeker_hive", lv = 3, price = 3, path = 2, name = "GUARD BEES",
		desc = "Two drones orbit you and each swats one enemy shot, then rebuilds for a few seconds." },
	"hive_honey": { weapon = "seeker_hive", lv = 4, price = 5, path = 2, name = "HONEY PLATING",
		desc = "Every third shot your bees swat patches one hull cell." },
	"hive_fort": { weapon = "seeker_hive", lv = 5, price = 8, path = 2, fin = true, name = "HIVE FORT",
		desc = "Evolution finisher. Six bees orbit you, rebuild faster, and dive at whatever shot at you." },
	"hive_sting": { weapon = "seeker_hive", lv = 3, price = 3, path = 3, name = "STINGERS",
		desc = "Pointier drones. Each one hits 25% harder." },
	"hive_stack": { weapon = "seeker_hive", lv = 4, price = 5, path = 3, name = "LOCK STACK",
		desc = "Hive Lock paints two more locks, and a bot can carry three." },
	"hive_mark": { weapon = "seeker_hive", lv = 5, price = 8, path = 3, fin = true, name = "QUEEN'S MARK",
		desc = "Evolution finisher. Every drone hit marks a bot. At five marks it pops for one huge hit. Made for bosses." },
}
## Each weapon's tree: its first upgrade, then three paths of [V3, V4, V5 finisher].
const TREE := {
	"arc_lancer": { root = "lancer_cool", paths = [
		{ name = "STORM", tag = "chain lightning", ids = ["lancer_bounce", "lancer_cling", "lancer_thunder"] },
		{ name = "RAIL", tag = "one huge shot", ids = ["lancer_cold", "lancer_lens", "lancer_rail"] },
		{ name = "MELTDOWN", tag = "heat is a weapon", ids = ["lancer_hot", "lancer_twin", "lancer_melt"] }] },
	"scatter_bloom": { root = "bloom_thorn", paths = [
		{ name = "WILDFLOWER", tag = "area denial", ids = ["bloom_wide", "bloom_pollen", "bloom_bramble"] },
		{ name = "LONG STEM", tag = "shotgun at range", ids = ["bloom_choke", "bloom_slug", "bloom_sunflower"] },
		{ name = "PETAL PUNCH", tag = "up-close brawler", ids = ["bloom_reach", "bloom_reload", "bloom_bouquet"] }] },
	"thump_lobber": { root = "lobber_long", paths = [
		{ name = "BOUNCER", tag = "trick shots", ids = ["lobber_bounce", "lobber_super", "lobber_pinball"] },
		{ name = "SMART", tag = "fire and forget", ids = ["lobber_homing", "lobber_sticky", "lobber_tracker"] },
		{ name = "BIG ONE", tag = "one big bang", ids = ["lobber_heavy", "lobber_mother", "lobber_mega"] }] },
	"seeker_hive": { root = "hive_quick", paths = [
		{ name = "SWARM", tag = "summoner", ids = ["hive_brood", "hive_rehatch", "hive_endless"] },
		{ name = "GUARD", tag = "tank", ids = ["hive_guard", "hive_honey", "hive_fort"] },
		{ name = "STING", tag = "boss hunter", ids = ["hive_sting", "hive_stack", "hive_mark"] }] },
}
## each weapon's mods (root, then every path in order); older code and the cutaway read it
const BOARD := {
	"arc_lancer": ["lancer_cool", "lancer_bounce", "lancer_cling", "lancer_thunder", "lancer_cold", "lancer_lens", "lancer_rail", "lancer_hot", "lancer_twin", "lancer_melt"],
	"scatter_bloom": ["bloom_thorn", "bloom_wide", "bloom_pollen", "bloom_bramble", "bloom_choke", "bloom_slug", "bloom_sunflower", "bloom_reach", "bloom_reload", "bloom_bouquet"],
	"thump_lobber": ["lobber_long", "lobber_bounce", "lobber_super", "lobber_pinball", "lobber_homing", "lobber_sticky", "lobber_tracker", "lobber_heavy", "lobber_mother", "lobber_mega"],
	"seeker_hive": ["hive_quick", "hive_brood", "hive_rehatch", "hive_endless", "hive_guard", "hive_honey", "hive_fort", "hive_sting", "hive_stack", "hive_mark"],
}
const RETOOL_FEE := 2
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
	if why_not(id) != "": return false
	if not spend_nibs(int(MODS[id].price)): return false
	_mods()[id] = true
	Game.save()
	return true

## The weapon's chosen path (1-3), or 0 while none is picked. A path is picked by owning any of its mods.
static func path_of(w: String) -> int:
	for k in 3:
		for id in TREE[w].paths[k].ids:
			if owned(id): return k + 1
	return 0

## The mod before this one in the tree ("" for a weapon's first upgrade).
static func prev_of(id: String) -> String:
	var it: Dictionary = MODS[id]
	if int(it.path) == 0: return ""
	var ids: Array = TREE[it.weapon].paths[int(it.path) - 1].ids
	var i := ids.find(id)
	return TREE[it.weapon].root if i <= 0 else ids[i - 1]

## Why this mod can't be bought right now ("" when it can, nibs aside): owned, level, path closed, or the one
## before it isn't fitted yet.
static func why_not(id: String) -> String:
	var it: Dictionary = MODS[id]
	if owned(id): return "owned"
	var p := path_of(it.weapon)
	if int(it.path) > 0 and p > 0 and p != int(it.path): return "closed"
	if not slot_open(id): return "level"
	var pr := prev_of(id)
	if pr != "" and not owned(pr): return "prev"
	return ""

## Re-tool: drop the weapon's path, refund its nibs minus RETOOL_FEE. Its first upgrade stays.
static func retool(w: String) -> int:
	var refund := 0
	for k in 3:
		for id in TREE[w].paths[k].ids:
			if owned(id): refund += int(MODS[id].price); _mods().erase(id)
	if refund <= 0: return 0
	refund = maxi(0, refund - RETOOL_FEE)
	add_nibs(refund)
	Game.save()
	return refund

## Saves from the flat 4-slot bench can own mods on more than one path: keep the path worth the most nibs
## and refund the others in full.
static func migrate() -> void:
	if is_off(): return
	var changed := false
	for w in TREE:
		var worth := [0, 0, 0]
		for k in 3:
			for id in TREE[w].paths[k].ids:
				if owned(id): worth[k] += int(MODS[id].price)
		var keep := -1
		for k in 3:
			if worth[k] > 0 and (keep < 0 or worth[k] > worth[keep]): keep = k
		for k in 3:
			if k == keep or worth[k] == 0: continue
			for id in TREE[w].paths[k].ids: _mods().erase(id)
			add_nibs(worth[k]); changed = true
	if changed: Game.save()

## The cutaway's line for a weapon reaching `lv`.
static func slot_text(w: String, lv: int) -> String:
	if is_off() or not TREE.has(w): return ""
	if lv == 2: return "NEW UPGRADE AT GIZMART: %s" % MODS[TREE[w].root].name
	var p := path_of(w)
	if lv == 3 and p == 0: return "PICK YOUR UPGRADE PATH AT GIZMART"
	if p == 0: return ""
	var id: String = TREE[w].paths[p - 1].ids[lv - 3]
	return ("EVOLUTION FINISHER AT GIZMART: %s" if lv == 5 else "NEW UPGRADE AT GIZMART: %s") % MODS[id].name

## Bench switch for a fitted mod. Returns the new state.
static func toggle(id: String) -> bool:
	if not owned(id): return false
	var m := _mods()
	m[id] = not bool(m[id])
	Game.save()
	return m[id]

## Which mod rows a kiosk lists: for each weapon Vesk owns, its first upgrade, then (path picked) that path's
## mods up to the next one it can't take yet, or (no path) the three V3 choices.
static func bench_ids() -> Array:
	var out: Array = []
	if is_off() or Game.combat == null: return out
	for w in TREE:
		if not Game.has(w): continue
		var root: String = TREE[w].root
		out.append(root)
		if not owned(root): continue
		var p := path_of(w)
		if p == 0:
			for k in 3: out.append(TREE[w].paths[k].ids[0])
			continue
		for id in TREE[w].paths[p - 1].ids:
			out.append(id)
			if not owned(id): break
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
	_late_migrate.call_deferred()
	if OS.get_cmdline_user_args().has("--tuneup-test"): _test.call_deferred()

func _debug_flags() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return   # after the level start has set up (or reset) Game.data
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nibs="): Game.data["nibs"] = int(a.substr(7))
		elif a.begins_with("--mod=") and MODS.has(a.substr(6)): _mods()[a.substr(6)] = true
		elif a == "--all-mods":   # testing: every mod on every path, the tree's rules aside
			for id in MODS: _mods()[id] = true
		elif a.begins_with("--wxp=") and Game.combat:   # testing: <weapon>:<level> sets that weapon's level
			var wq := a.substr(6).split(":")
			if Game.combat.wdata.has(wq[0]) and wq.size() > 1:
				var lv := clampi(int(wq[1]), 1, 5)
				Game.combat.wdata[wq[0]].xp = 0 if lv <= 1 else int(Game.combat.XP_STEPS[lv - 2]) + (12 if lv < 5 else 0)
		elif a.begins_with("--mod-path="):   # testing: <weapon>:<1-3> owns that weapon's whole path
			var q := a.substr(11).split(":")
			if TREE.has(q[0]) and q.size() > 1:
				_mods()[TREE[q[0]].root] = true
				for id in TREE[q[0]].paths[clampi(int(q[1]), 1, 3) - 1].ids: _mods()[id] = true

func _late_migrate() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	if not OS.get_cmdline_user_args().has("--all-mods"): migrate()

## f792: Continue has just read the save (_late_migrate ran on the title's blank data)
func reload_from_save() -> void:
	if preload("res://scripts/level/f792/f792.gd").ON and not OS.get_cmdline_user_args().has("--all-mods"): migrate()

func _on_found(kind: String, id: String) -> void:
	match kind:
		"cache": if id.begins_with("sec_"): _pay(1, preload("res://scripts/level/text495/text495.gd").v("Secret cache", "Secret stash"))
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
	var fort := on("hive_fort")   # Hive Fort finisher: six bees, quicker rebuild, they dive at the shooter
	var nb := 6 if fort else 2
	if _bees.size() != nb:
		for b in _bees: b.node.queue_free()
		_bees.clear()
		_make_bees(nb)
	var c: Vector3 = Game.player.global_position + Vector3(0, 1.25, 0)
	for i in _bees.size():
		var b: Dictionary = _bees[i]
		b.cd = maxf(0.0, b.cd - dt)
		var a := _t * 3.2 + i * TAU / _bees.size()
		var pos := c + Vector3(cos(a) * (1.15 if fort else 0.95), sin(_t * 5.0 + i) * 0.12, sin(a) * 0.95)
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
		bee.cd = GUARD_REBUILD * (0.6 if fort else 1.0)
		FX.sparks(sp, Color(1.0, 0.85, 0.3), 14, 5.0); FX.ring(sp, Color(1.0, 0.8, 0.3), 0.35)
		Snd.at("bolt_hit", sp, -2, 0.1, 0.0)
		s.node.queue_free(); shots.remove_at(k)
		blocked += 1
		if on("hive_honey") and blocked % 3 == 0 and Game.combat.has_method("heal"):   # Honey Plating
			Game.combat.heal(1)
			if Game.combat.has_method("float_text"): Game.combat.float_text(c + Vector3(0, 0.6, 0), "+1 HULL", Color(1.0, 0.85, 0.3), 30)
		if fort and Game.combat.has_method("_rehatch"): Game.combat._rehatch(sp, { dmg = 2.5 })
		if Game.combat.has_method("float_text"): Game.combat.float_text(sp + Vector3(0, 0.4, 0), "SWAT!", Color(1.0, 0.85, 0.3), 34)

func _make_bees(count: int) -> void:
	if _bee_mat == null:
		_bee_mat = StandardMaterial3D.new(); _bee_mat.albedo_color = Color(1.0, 0.8, 0.25)
		_bee_mat.emission_enabled = true; _bee_mat.emission = Color(1.0, 0.7, 0.2); _bee_mat.emission_energy_multiplier = 2.5
	for i in count:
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

func _own_path(w: String, k: int) -> void:
	for id in BOARD[w]: _mods().erase(id)
	_mods()[TREE[w].root] = true
	for id in TREE[w].paths[k - 1].ids: _mods()[id] = true

func _test() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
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
	Game.data["nibs"] = 2
	if giz and giz.kiosks.size() > 0:
		c.wdata["scatter_bloom"].xp = c.XP_STEPS[0]
		giz._open(0, false)
		var listed: bool = giz.rows.any(func(r): return r.id == "bench")
		_check(listed, "kiosk lists the Tune-Up Bench row", fails)
		giz._buy("bench")
		_check(giz.bench.visible and not giz.panel.visible, "the row opens the bench screen", fails)
		giz.bench.weapon = "scatter_bloom"; giz.bench.row = 0
		giz.bench._press(giz.bench.sel_id())
		_check(on("bloom_thorn") and nibs() == 0, "bought Thorny Petals on the bench screen", fails)
		giz.bench._close()
		_check(giz.panel.visible, "back to the shop", fails)
		giz._close()
	else: _check(false, "no Gizmart kiosk to test", fails)
	# the tree: V3 picks a path, the others close, re-tool refunds minus the fee
	Game.data["nibs"] = 40
	c.wdata["arc_lancer"].xp = c.XP_STEPS[1]
	_check(bench_ids().has("lancer_bounce") and bench_ids().has("lancer_cold") and bench_ids().has("lancer_hot"), "no path yet: the bench offers all three V3 picks", fails)
	_check(buy("lancer_bounce") and path_of("arc_lancer") == 1, "buying Bounce Bolts picks the Storm path", fails)
	_check(why_not("lancer_cold") == "closed" and not buy("lancer_cold"), "the Rail path is closed", fails)
	_check(why_not("lancer_cling") == "level", "Static Cling waits for V4", fails)
	c.wdata["arc_lancer"].xp = c.XP_STEPS[2]
	_check(buy("lancer_cling"), "V4 opens Static Cling", fails)
	var before := nibs()
	_check(retool("arc_lancer") == 6 and nibs() == before + 6 and path_of("arc_lancer") == 0 and owned("lancer_cool"), "re-tool refunds 3+5-2 and keeps Cool Coils", fails)
	_mods()["lancer_bounce"] = true; _mods()["lancer_cold"] = true; _mods()["lancer_twin"] = true
	before = nibs(); migrate()
	_check(path_of("arc_lancer") == 3 and nibs() == before + 6, "an old save keeps its priciest path and refunds the rest", fails)
	# effects: every weapon at V5, one path at a time
	for w in BOARD: c.wdata[w].xp = c.XP_STEPS[3]
	var p: Vector3 = Game.player.global_position + Vector3(0, 1.2, 0)
	var fwd := Vector3(0, 0, -1)
	var n0 := 0
	# Arc Lancer, Rail: Cool Coils, Cold Start, Focus Lens, Sky Rail
	_own_path("arc_lancer", 2)
	c.heat = 0.0; c.overheated = false; c.cool = 0.0; c.current = "arc_lancer"
	c._fire_lancer(p, fwd)
	var b: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(absf(c.heat - (0.03 - 0.003 * 4) * 0.75) < 0.0005, "Cool Coils heat x0.75 (%.4f)" % c.heat, fails)
	_check(b.dmg > 3.0 and absf((b.vel as Vector3).length() - 105.0) < 0.5, "Cold Start x3 (%.2f) and Focus Lens speed" % b.dmg, fails)
	c.cool = 0.0
	c._fire_lancer(p, fwd)
	_check(c.bolts[c.bolts.size() - 1].dmg < 2.0, "only the first bolt from cold is boosted", fails)
	n0 = c.bolts.size(); var r0: int = c.rails; c.heat = 0.8; c._fire_vent(p, fwd)
	_check(c.rails == r0 + 1 and c.bolts.size() == n0, "Sky Rail replaces the lance", fails)
	# Arc Lancer, Meltdown: Hot Hands, Twin Lance, Meltdown
	_own_path("arc_lancer", 3)
	c.heat = 0.6; c.cool = 0.0; c._fire_lancer(p, fwd)
	_check(c.bolts[c.bolts.size() - 1].dmg > 1.9, "Hot Hands x1.3 past half heat (%.2f)" % c.bolts[c.bolts.size() - 1].dmg, fails)
	n0 = c.bolts.size(); c.heat = 0.8; c._fire_vent(p, fwd)
	_check(c.bolts.size() - n0 == 2, "Twin Lance fires 2 lances (%d)" % (c.bolts.size() - n0), fails)
	var nv: int = c.novas; c.heat = 0.995; c.cool = 0.0; c._fire_lancer(p, fwd)
	_check(c.novas == nv + 1 and not c.overheated and c.heat < 0.1, "Meltdown bursts instead of jamming", fails)
	# Scatter Bloom, Wildflower / Long Stem / Petal Punch
	_own_path("scatter_bloom", 1)
	n0 = c.bolts.size(); c._fire_scatter(p, fwd)
	var pel: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(c.bolts.size() - n0 >= 16 and int(pel.get("pierce", 0)) == 2, "Wide Petals 16 pellets, Thorny Petals pierce (%d)" % (c.bolts.size() - n0), fails)
	_own_path("scatter_bloom", 2)
	n0 = c.bolts.size(); c._fire_scatter(p, fwd)
	var seed: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(c.bolts.size() - n0 == 1 and seed.kind == "seed", "Sunflower Slug fires one seed", fails)
	n0 = c.bolts.size(); c._seed_burst(seed, p + fwd * 6.0, null)
	_check(c.bolts.size() - n0 == 14, "the seed bursts into 14 petals", fails)
	# Thump Lobber, Bouncer / Big One
	_own_path("thump_lobber", 1)
	c._spawn_bomb(p, Vector3(0, 5, -8), 5, true)
	var sm: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(sm.pin and int(sm.bounces) == 3, "Pinball Party bomblets bounce 3 times", fails)
	_own_path("thump_lobber", 3)
	c._spawn_bomb(p, Vector3(0, 5, -8), 5, false)
	var bm: Dictionary = c.bolts[c.bolts.size() - 1]
	var after: Array = []
	c._bomb_burst(bm, p + fwd * 8.0, after)
	_check(after.is_empty() and float(bm.radius) > 5.0, "Mega Thump: one big blast, no bomblets (r %.1f)" % float(bm.radius), fails)
	n0 = c.bolts.size()
	var smalls_before: int = c.bolts.filter(func(x): return x.kind == "bomb" and x.small).size()
	bm.life = 1.0; c._airburst()
	_check(c.bolts.filter(func(x): return x.kind == "bomb" and x.small).size() - smalls_before >= 4, "Mother Thump drops 4+ bomblets", fails)
	_own_path("thump_lobber", 2)
	c._spawn_bomb(p, Vector3(0, 5, -8), 5, false)
	_check(c.bolts[c.bolts.size() - 1].get("home", false), "Homing Fuse", fails)
	# Seeker Hive, Swarm / Sting / Guard
	_own_path("seeker_hive", 1)
	c.wdata["seeker_hive"].ammo = 50
	n0 = c.bolts.size(); c._fire_seeker(p, fwd)
	_check(c.bolts.size() - n0 == 8, "Bigger Brood: 8 drones at V5 (%d)" % (c.bolts.size() - n0), fails)
	_own_path("seeker_hive", 3)
	n0 = c.bolts.size(); c._fire_seeker(p, fwd)
	var dr: Dictionary = c.bolts[c.bolts.size() - 1]
	_check(absf(dr.dmg - (1.3 + 0.15 * 4) * 1.25) < 0.05, "Stingers x1.25 (%.2f)" % dr.dmg, fails)
	c.current = "seeker_hive"
	_check(int(c.secondary_state().max) == 9, "Lock Stack: 9 locks at V5", fails)
	_own_path("seeker_hive", 2)
	# Guard Bees (Hive Fort: six) swat a shot aimed at Vesk
	await get_tree().physics_frame; await get_tree().physics_frame
	_check(_bees.size() == 6, "Hive Fort: six bees (%d)" % _bees.size(), fails)
	var hp: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	c.enemy_shot(hp + Vector3(0, 0, -6), hp)
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check(blocked >= 1, "Guard Bees swat a shot (%d)" % blocked, fails)
	# --no-tuneup leaves owned mods inert (static check only: the flag is read at call time)
	print("[tuneup-test] %s (%d failed)" % ["ALL PASS" if fails.is_empty() else "FAILED", fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
