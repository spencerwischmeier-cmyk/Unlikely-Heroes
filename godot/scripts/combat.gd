extends Node3D
## Combat: Vesk's four weapons, the bots' shots, sprocket / repair cell / ammo pickups and floating
## damage numbers. Targets are nodes in the "targets" group with `damage(amount, point, dir)`, `dead`
## and `center()`.
##
## Weapons (ids match Game.unlock / Gizmart stock):
##   arc_lancer     rapid bolts, never runs dry but overheats          V5 "ARC STORM": bolts arc to a 2nd bot
##   scatter_bloom  a fan of pellets, short range, big hits            V5 "FULL BLOOM": pellets pierce, petal ring
##   thump_lobber   arcing bomb that bounces once and thumps (splash)  V5 "THUMP CLUSTER": splits into 3 bomblets
##   seeker_hive    a swarm of homing micro-drones                     V5 "QUEEN HIVE": 6 drones that re-target
## Secondaries, all on the fire button (no extra buttons; the wheel, HUD panel and reticle show them):
##   arc_lancer     VENT LANCE   let go of fire while the heat is past half: the heat leaves as one piercing
##                               lance (hits hard enough to crack plating). Overheating loses it.      --no-lance-vent
##   scatter_bloom  PETAL PUNCH  a point-blank blast also shoves the bots in front back and hits harder --no-petal-punch
##   thump_lobber   AIRBURST     press fire again while a bomb is flying to set it off in the air      --no-airburst
##   seeker_hive    HIVE LOCK    keep holding fire to paint locks on bots near the crosshair, let go (or fill
##                               up) to send a homing drone at each lock, harder hitting, for one round  --no-hive-lock
## `--no-weapon-secondaries` turns all four off. Muzzle flash, recoil, trails and impacts: systems/weapon_feel.gd.
## combat24 (combat24.gd, `--no-combat24`): a wrench hit rattles a bot (blaster hits x1.5 for a moment), a swing
## that connects cools the Arc Lancer, each weapon keeps its own refire timer.
## weapons25 (weapons25.gd, `--no-weapons25`): a job per weapon. Hive Lock costs a round per 2 drones, drones need
## room to fly and can't crack plating; Scatter Bloom pellets hit harder point blank and its blast swats bot shots.
## Each weapon levels V1-V5 through kills (weapon XP). Ammo, XP and the held weapon are saved in
## Game.data.weapons / Game.data.weapon. A weapon is usable once Game.has(id).

signal nuts_changed(total: int)
signal hull_changed(hull: int, healed: bool)
signal hit_marker(kill: bool)
signal weapon_changed(id: String)
signal ammo_changed(id: String, ammo: int, max_ammo: int)
signal weapon_xp(id: String, level: int, frac: float)
signal weapon_level_up(id: String, level: int)

const W455 := preload("res://scripts/level/wrench455/wrench455.gd")
const C24 := preload("res://scripts/combat24.gd")
const O714 := preload("res://scripts/level/o714/o714.gd")   # o714: the cost of this tick (`--no-o714`)
const A35 := preload("res://scripts/audio35.gd")   # audio35 (`--no-audio35`)
const I674 := preload("res://scripts/level/i674/i674.gd")   # i674: words and numbers never fill the middle (`--no-i674`)
const W25 := preload("res://scripts/weapons25.gd")
const G38Curve := preload("res://scripts/level/difficulty_curve.gd")   # gentle38: per-level / per-zone curve (`--no-gentle38`)
const M330 := preload("res://scripts/level/melee330/melee330.gd")   # melee330: the wrench hits what it passes (`--no-melee330`)
const H495 := preload("res://scripts/level/hurt495/hurt495.gd")   # hurt495: how a hit on Vesk reads (`--no-hurt495`)
const K318 := preload("res://scripts/level/knock318/knock318.gd")   # knock318: no knock-offs from small hits (`--no-knock318`)
const Crew194 := preload("res://scripts/level/crew194/crew194.gd")   # crew194: no off-screen shots in the first fights (`--no-crew194`)
const X59 := preload("res://scripts/systems/fx59.gd")   # fx59: combat visual effects (`--no-fx59`)
const Tune := preload("res://scripts/systems/tuneup.gd")   # Tune-Up Bench weapon mods (Tune.on(id); `--no-tuneup`)
const _BASE_HULL := 8   # Normal's hull; internal: read max_hull, which follows the difficulty
## Difficulty (Game.difficulty): enemy damage multiplier (fractions carry over between hits), how far
## apart enemy shots are spaced and how many bots may aim at once, the hull size, and whether reaching
## a checkpoint tops the hull up. Normal (index 1) is the game as tuned and changes nothing.
const DIFF := [
	{ name = "RELAXED", dmg = 0.5, gap = 1.75, aimers = 1, hull = 10, cp_refill = true },
	{ name = "NORMAL", dmg = 1.0, gap = 1.0, aimers = 2, hull = 8, cp_refill = false },
	{ name = "SPICY", dmg = 1.5, gap = 0.7, aimers = 2, hull = 6, cp_refill = false },
]
var max_hull := _BASE_HULL
# upgrade knobs, set by systems/upgrades.gd (defaults = no upgrades)
var hull_bonus := 0          # extra hull cells (Hull Plates)
var ammo_mult := 1.0         # magazine size (Ammo Pouch)
var wrench_dash := false     # a wrench hit readies the dash (Spark Wrench)
var magnet := 1.0            # pickup pull radius (Scrap Magnet)
var dmg_carry := 0.0
var dmg_taken := 0          # hull lost to hits this run (tests read it)
var shots_fired := 0
var player: CharacterBody3D
var nuts := 0
var hull := _BASE_HULL
var hull_given := 0          # f790: cells a bigger hull gave / didn't pay out again when the difficulty was changed
var hull_owed := 0
var invuln := 0.0
var nut_chain := 0
var nut_snd := 0   # collect324: collect sounds started (log counter)
var nut_last := 0
var no_nut_juice := OS.get_cmdline_user_args().has("--no-nut-juice")

const ORDER := ["arc_lancer", "scatter_bloom", "thump_lobber", "seeker_hive"]
const WEAPONS := {
	"arc_lancer": { name = "ARC LANCER", v5 = "ARC STORM", color = Color(0.45, 0.95, 1.0), ammo = [0, 0, 0, 0, 0],
		blurb = "Rapid bolts. Never runs dry, but mind the heat." },
	"scatter_bloom": { name = "SCATTER BLOOM", v5 = "FULL BLOOM", color = Color(1.0, 0.45, 0.65), ammo = [24, 28, 32, 36, 42],
		blurb = "A fan of petal shrapnel. Get close." },
	"thump_lobber": { name = "THUMP LOBBER", v5 = "THUMP CLUSTER", color = Color(0.5, 1.0, 0.45), ammo = [10, 12, 14, 16, 20],
		blurb = "Lobs bouncing thump-bombs over cover." },
	"seeker_hive": { name = "SEEKER HIVE", v5 = "QUEEN HIVE", color = Color(1.0, 0.8, 0.25), ammo = [30, 35, 40, 45, 55],
		blurb = "Homing micro-drones find the bots for you." },
}
## kills needed (in total) to reach V2, V3, V4, V5. Slowed 2026-12-09 (Spencer): weapons now level across the whole
## 15-level game, not inside Skyharbor. Level 1 has ~85 bot kills, so the favourite gun ends it at about V3 and the
## bought ones at V2; V5 lands mid-game. Gizmart's planned weapon mods unlock by weapon level, so the level matters.
## `--old-xp` puts the old steps back (A/B).
const XP_STEPS_OLD := [5, 12, 22, 35]
const XP_STEPS_NEW := [15, 40, 85, 160]
static var XP_STEPS: Array = XP_STEPS_OLD if OS.get_cmdline_user_args().has("--old-xp") else XP_STEPS_NEW
const GOLD := Color(1.0, 0.82, 0.3)
## the secondary of each weapon: its name and the short how-to the wheel, HUD and shop show
const SECONDARY := {
	"arc_lancer": { name = "VENT LANCE", how = "Fire till it runs hot, then let go", flag = "--no-lance-vent" },
	"scatter_bloom": { name = "PETAL PUNCH", how = "Blast up close to shove bots back", flag = "--no-petal-punch" },
	"thump_lobber": { name = "AIRBURST", how = "Press fire again to pop it mid-air", flag = "--no-airburst" },
	"seeker_hive": { name = "HIVE LOCK", how = "Hold fire on bots to lock, let go", flag = "--no-hive-lock" },
}
## what each level adds (the level-up card says it), index = level - 1
const PERKS := {
	"arc_lancer": ["", "Faster bolts, cooler coils.", "Fatter bolts. Vent Lance pierces 3 bots.", "Harder hits, slower heat.", "ARC STORM: bolts and lances arc to a 2nd bot!"],
	"scatter_bloom": ["", "+1 pellet, tighter bloom.", "+1 pellet. Petal Punch shoves harder.", "+1 pellet, longer Punch reach.", "FULL BLOOM: 14 piercing pellets!"],
	"thump_lobber": ["", "Bigger thump, bigger mag.", "Bigger blast. Airbursts reach further.", "Faster lobs, bigger blast.", "THUMP CLUSTER: every bomb splits in 3!"],
	"seeker_hive": ["", "+1 drone, +1 lock.", "Faster locks, harder drones.", "+1 drone, +1 lock.", "QUEEN HIVE: 6 drones, 7 locks, re-targeting!"],
}

var current := "arc_lancer"
var wheel_open := false          # set by the weapon wheel: no firing while it is up
var wdata := {}                  # id -> { ammo: int, xp: int }
var ready_ms := {}               # combat24 quick draw: id -> msec its own refire timer ends (while holstered)

# Arc Lancer: never runs dry but overheats
var heat := 0.0
var overheated := false
var cool := 0.0
const LANCER_INTERVAL := 0.12
const LANCER_DMG := 1.0

# ---- weapon feel and secondaries (see the header)
var feel: Node = null            # systems/weapon_feel.gd registers itself: muzzle flash, recoil, trails, impacts
var fire_kick := 1.0             # how hard the last shot kicked (player.gd's arm and gun recoil read it)
var sec_off := {}                # weapon id -> true when its secondary is switched off by a flag
var fire_prev := false
var fire_held := 0.0             # seconds the fire button has been held
const VENT_MIN := 0.45           # Vent Lance: heat needed when fire is let go
const VENT_HOLD := 0.3
var vents := 0                   # counts for the weapon test
var punches := 0
var airbursts := 0
var bloom_shots := 0             # Scatter Bloom shots (Seed Slug counts them; pellets carry it for Pollen Puff and brambles)
var brambles: Array = []         # Bramble Patch: { node, pos, t, tick }
var _pollen_n := {}                # "shot:bot" -> petals from that shot on that bot
var _bramble_shot := {}          # shot -> patches it has grown
var _trk_recent: Array = []      # Tracker Pops: bots picked lately, so bomblets spread out
var rails := 0                   # (counts for the tests)
var novas := 0
var mark_pops := 0
var locked_volleys := 0
# Hive Lock
var locks: Array = []            # painted targets in order (a bot can carry 2)
var lock_t := 0.0
var lock_idle := 0.0
var lock_full_t := 0.0
var hive_hold := 0.0             # held time since the last volley
var hive_first := false          # this hold's opening volley hasn't gone out yet (it waits out the cooldown)
const LOCK_START := 0.28
# foes41 tap buffer (`--no-tap-buffer`): a quick tap of the Scatter Bloom, Thump Lobber or Seeker Hive that lands
# while the weapon is still cycling (its refire cooldown, or the quick-draw after a swap) used to be lost when it was
# let go before the cooldown ran out (a Hive tap 0.1 s after a swap, or tapping in rhythm a hair early). Now a tap
# up to TAP_BUFFER s before the weapon is ready fires as soon as it is.
const TAP_BUFFER := 0.35
var tap_buf := 0.0
var no_tap_buffer := OS.get_cmdline_user_args().has("--no-tap-buffer")
var tap_buffered := 0            # (counts for the weapon test)
const LOCK_MAX := [3, 4, 4, 5, 7]
var lance_mat: StandardMaterial3D
var bomb_band: TorusMesh
var _lite_lights: bool = preload("res://scripts/device.gd").tier() == "phone"

## What dealt the hit being applied right now (bolt, lance, pellet, punch, bomb, airburst, seeker, hive_lock, arc,
## wrench, finisher, slam, stomp, parry; "" = something else). Set around each damage call for the combat probe
## (systems/zz_combat_probe.gd) and combat24's mix rules.
var src := ""
var fired := {}             # weapon id -> shots fired (the combat probe reads it)
var bolts: Array = []       # player projectiles { node, vel, life, dmg, wpn, kind, ... }
var shots: Array = []       # enemy shots
var _no_c324 := OS.get_cmdline_user_args().has("--no-collect324")   # collect324: pickups ignore Vesk's own body, hop over walls (p.wp), collect sound throttle
var _nut_snd_t := 0
var _no_wallet313 := OS.get_cmdline_user_args().has("--no-wallet313")   # --no-wallet313: fallen sprockets are lost again
var pickups: Array = []     # { node, vel, t, kind }

var bolt_mesh: CapsuleMesh
var pellet_mesh: SphereMesh
var bomb_mesh: SphereMesh
var drone_mesh: PrismMesh
var bolt_mat: StandardMaterial3D
var gold_mat: StandardMaterial3D
var pellet_mat: StandardMaterial3D
var bomb_mat: StandardMaterial3D
var bomb_glow: StandardMaterial3D
var drone_mat: StandardMaterial3D
var shot_mat: StandardMaterial3D
var nut_mesh: Mesh
var nut_mat: StandardMaterial3D
var cell_mat: StandardMaterial3D
var ammo_mesh: Mesh
var ammo_mat: StandardMaterial3D

func _ready() -> void:
	no_turns = OS.get_cmdline_user_args().has("--no-turns")
	var args := OS.get_cmdline_user_args()
	for id in SECONDARY:
		if args.has("--no-weapon-secondaries") or args.has(SECONDARY[id].flag): sec_off[id] = true
	apply_difficulty()
	Game.checkpoint_reached.connect(func(_p): if diff().cp_refill and hull > 0 and hull < max_hull: heal(max_hull))
	Game.nuts_changed.connect(_on_nuts)
	Game.item_unlocked.connect(_on_unlocked)
	# bots sometimes drop an ammo canister (only when an owned weapon is short)
	Game.bot_killed.connect(func(_b, pos, _k): if randf() < 0.25: drop_ammo(pos + Vector3(0, 0.3, 0)))
	bolt_mesh = CapsuleMesh.new(); bolt_mesh.radius = 0.05; bolt_mesh.height = 1.0
	pellet_mesh = SphereMesh.new(); pellet_mesh.radius = 0.07; pellet_mesh.height = 0.14; pellet_mesh.radial_segments = 8; pellet_mesh.rings = 4
	G1061.pellet(pellet_mesh)      # g1061: round (PC)
	bomb_mesh = SphereMesh.new(); bomb_mesh.radius = 0.2; bomb_mesh.height = 0.4
	drone_mesh = PrismMesh.new(); drone_mesh.size = Vector3(0.16, 0.26, 0.08)
	bolt_mat = _glow(Color(0.6, 0.98, 1.0), 8.0)
	gold_mat = _glow(Color(1.0, 0.85, 0.45), 9.0)
	pellet_mat = _glow(Color(1.0, 0.5, 0.7), 7.0)
	bomb_mat = StandardMaterial3D.new(); bomb_mat.albedo_color = Color(0.25, 0.55, 0.3); bomb_mat.metallic = 0.6; bomb_mat.roughness = 0.35
	bomb_glow = _glow(Color(0.6, 1.0, 0.4), 6.0)
	drone_mat = _glow(Color(1.0, 0.8, 0.3), 6.0)
	shot_mat = _glow(Color(1.0, 0.25, 0.15), 8.0)
	lance_mat = _glow(Color(0.85, 1.0, 1.0), 12.0)
	bomb_band = TorusMesh.new(); bomb_band.inner_radius = 0.17; bomb_band.outer_radius = 0.23   # one band for every bomb
	var nm := TorusMesh.new(); nm.inner_radius = 0.07; nm.outer_radius = 0.17; nm.ring_segments = 6; nm.rings = 6
	nut_mesh = P505.nut() if P505.ON else nm      # pick505: the drops up close (PC)
	nut_mat = StandardMaterial3D.new(); nut_mat.albedo_color = Color(1.0, 0.76, 0.24); nut_mat.metallic = 1.0; nut_mat.roughness = 0.22
	nut_mat.emission_enabled = true; nut_mat.emission = Color(0.4, 0.22, 0.0); nut_mat.emission_energy_multiplier = 0.6
	cell_mat = _glow(Color(0.3, 1.0, 0.55), 3.0)
	var am := BoxMesh.new(); am.size = Vector3(0.34, 0.22, 0.22)
	ammo_mesh = P505.ammo() if P505.ON else am
	ammo_mat = _glow(Color(1.0, 0.55, 0.2), 2.5)
	_load_weapons()
	if OS.get_cmdline_user_args().has("--all-weapons"):
		for id in ORDER: Game.data.unlocked[id] = true
		_load_weapons()

func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m

func _on_nuts(n: int) -> void:
	nuts = n; nuts_changed.emit(n)

# ---------- weapon state, levels and saving ----------
## Reads ammo / XP / the held weapon from Game.data (call again after loading a save).
func _load_weapons() -> void:
	var saved = Game.data.get("weapons", {})
	if not (saved is Dictionary): saved = {}
	wdata.clear()
	for id in ORDER:
		var s: Dictionary = saved.get(id, {})
		var d := { ammo = int(s.get("ammo", -1)), xp = int(s.get("xp", 0)) }
		if d.ammo < 0: d.ammo = max_ammo_of(id, d.xp)
		wdata[id] = d
	var w: String = str(Game.data.get("weapon", "arc_lancer"))
	current = w if usable(w) else "arc_lancer"
	_store()
	weapon_changed.emit(current)
	_emit_status(current)

func reload_from_save() -> void:
	_load_weapons()

func _store() -> void:
	var out := {}
	for id in wdata: out[id] = { ammo = wdata[id].ammo, xp = wdata[id].xp }
	Game.data["weapons"] = out
	Game.data["weapon"] = current

func _on_unlocked(id: String) -> void:
	if not WEAPONS.has(id): return
	wdata[id].ammo = max_ammo(id)
	_store(); Game.save()
	equip(id)

func usable(id: String) -> bool:
	return WEAPONS.has(id) and Game.has(id)

static func level_for_xp(xp: int) -> int:
	var lv := 1
	for s in XP_STEPS: if xp >= s: lv += 1
	return lv

func level(id: String) -> int:
	return level_for_xp(int(wdata.get(id, {}).get("xp", 0)))

## 0..1 progress toward the next level (1.0 at V5)
func xp_frac(id: String) -> float:
	var xp: int = wdata[id].xp
	var lv := level_for_xp(xp)
	if lv >= 5: return 1.0
	var lo: int = 0 if lv == 1 else XP_STEPS[lv - 2]
	var hi: int = XP_STEPS[lv - 1]
	return clampf(float(xp - lo) / float(hi - lo), 0.0, 1.0)

func max_ammo_of(id: String, xp: int) -> int:
	return int(round(WEAPONS[id].ammo[level_for_xp(xp) - 1] * ammo_mult))

func max_ammo(id: String) -> int:
	return max_ammo_of(id, wdata[id].xp)

func ammo(id: String) -> int:
	return wdata[id].ammo

func uses_ammo(id: String) -> bool:
	return max_ammo(id) > 0

func weapon_name(id: String) -> String:
	return WEAPONS[id].v5 if level(id) >= 5 else WEAPONS[id].name

func weapon_color(id: String) -> Color:
	return GOLD if level(id) >= 5 else WEAPONS[id].color

func owned_weapons() -> Array:
	return ORDER.filter(func(id): return usable(id))

func equip(id: String) -> bool:
	if not usable(id) or id == current: return false
	tap_buf = 0.0
	if C24.quick_draw:
		# combat24: each weapon keeps its own refire timer; the one coming out is ready in 0.12 s at most
		var now := preload("res://scripts/level/f939/f939.gd").ms()
		ready_ms[current] = now + int(maxf(cool, 0.0) * 1000.0)
		current = id
		var carried := cool     # what the old shared timer would have carried over
		cool = clampf((int(ready_ms.get(id, 0)) - now) / 1000.0, 0.12, 2.0)
		C24.stats.swaps += 1
		A35.quick_draw(maxf(carried, 0.15) - cool)     # audio35: a holster click when the swap saved a reload
	else:
		current = id; cool = maxf(cool, 0.15)
	Game.data["weapon"] = current
	Snd.play("weapon_switch", -4, 0.04)
	weapon_changed.emit(id)
	_emit_status(id)
	return true

func cycle(step: int) -> void:
	var owned := owned_weapons()
	if owned.size() < 2: return
	var i := owned.find(current)
	equip(owned[(i + step + owned.size()) % owned.size()])

func _emit_status(id: String) -> void:
	ammo_changed.emit(id, wdata[id].ammo, max_ammo(id))
	weapon_xp.emit(id, level(id), xp_frac(id))

func _add_xp(id: String, n: int) -> void:
	if not wdata.has(id): return
	var before := level(id)
	wdata[id].xp += n
	var after := level(id)
	if after > before:
		# a level up tops the weapon up to its new, bigger magazine
		if uses_ammo(id): wdata[id].ammo = max_ammo(id)
		weapon_level_up.emit(id, after)
		if OS.get_cmdline_user_args().has("--no-lvup-show"): Snd.play("weapon_v5" if after >= 5 else "weapon_levelup", -2, 0.0)   # else systems/levelup_show.gd plays the moment and its sounds
		Snd.bark("dodger" if randf() < 0.6 else "vesk", "levelup", 1.0)
		if player: FX.ring(player.global_position + Vector3(0, 0.1, 0), weapon_color(id), 1.4)
		if preload("res://scripts/level/f792/f792.gd").ON: _store()     # f792: the new level goes into this save, not the next one
		Game.save()
	_store()
	_emit_status(id)

## Ammo for one weapon (or the held one when id == ""). Returns rounds actually added.
func add_ammo(id: String, n: int) -> int:
	if id == "": id = current
	if not wdata.has(id) or not uses_ammo(id): return 0
	var before: int = wdata[id].ammo
	wdata[id].ammo = mini(max_ammo(id), before + n)
	_store(); _emit_status(id)
	return wdata[id].ammo - before

## Refill every owned weapon. Returns how many rounds were missing in total.
func refill_all() -> int:
	var missing := 0
	for id in owned_weapons():
		if uses_ammo(id): missing += max_ammo(id) - wdata[id].ammo; wdata[id].ammo = max_ammo(id)
	_store(); _emit_status(current)
	return missing

## Rounds missing across owned weapons (used by the Gizmart restock).
func ammo_missing() -> int:
	var m := 0
	for id in owned_weapons(): if uses_ammo(id): m += max_ammo(id) - wdata[id].ammo
	return m

## The owned ammo weapon that is emptiest (relative), preferring the held one.
func neediest_weapon() -> String:
	var best := ""
	var bf := 1.0
	for id in owned_weapons():
		if not uses_ammo(id): continue
		var f := float(wdata[id].ammo) / max_ammo(id)
		if id == current: f -= 0.15
		if f < bf: bf = f; best = id
	return best

# ---------- firing ----------
func try_fire(dt: float, want: bool, muzzle: Vector3, aim_point: Vector3, aim_dir: Vector3) -> bool:
	cool -= dt
	# the fire button's edges drive the secondaries
	var pressed := want and not fire_prev
	var released := fire_prev and not want
	var held_before := fire_held
	fire_prev = want
	fire_held = fire_held + dt if want else 0.0
	# the lancer cools down whatever is held
	if overheated:
		heat -= dt * 0.55
		if heat <= 0.45: overheated = false
	elif not (want and current == "arc_lancer") or cool > 0.0:
		heat = maxf(0.0, heat - dt * (0.5 if cool < -0.4 or current != "arc_lancer" else 0.1))
	if wheel_open or Game.input_locked:
		locks.clear(); hive_hold = 0.0; tap_buf = 0.0
		return false
	var dir := (aim_point - muzzle).normalized()
	if dir.dot(aim_dir) < 0.3: dir = aim_dir
	match current:
		"arc_lancer":
			if released and _vent_ok(held_before): return _fire_vent(muzzle, dir)
		"thump_lobber":
			if pressed and _airburst(): tap_buf = 0.0; return false
	# (tap buffer: a press while cycling is kept for the rest of the cooldown, if that is short; a hold fires anyway)
	if no_tap_buffer or current == "arc_lancer": tap_buf = 0.0
	elif pressed and cool > 0.0 and cool <= TAP_BUFFER: tap_buf = cool + 0.05
	elif want and cool <= 0.0: tap_buf = 0.0      # held until ready: the plain path below fires it
	else: tap_buf = maxf(tap_buf - dt, 0.0)
	var buffered := tap_buf > 0.0 and not want and cool <= 0.0
	if buffered: tap_buf = 0.0; tap_buffered += 1
	if current == "seeker_hive" and not buffered:
		var r := _hive_lock(dt, want, pressed, released, muzzle, dir)
		if r >= 0: return r == 1
	if not (want or buffered) or cool > 0.0: return false
	match current:
		"arc_lancer": return _fire_lancer(muzzle, dir)
		"scatter_bloom", "thump_lobber", "seeker_hive":
			if wdata[current].ammo <= 0:
				cool = 0.35; Snd.play("ammo_empty", -6, 0.0, 0.3); Snd.bark("vesk", "empty", 0.35)
				return false
			var ok := false
			match current:
				"scatter_bloom": ok = _fire_scatter(muzzle, dir)
				"thump_lobber": ok = _fire_lobber(muzzle, aim_point, dir)
				"seeker_hive": ok = _fire_seeker(muzzle, dir)
			if ok:
				fired[current] = int(fired.get(current, 0)) + 1
				wdata[current].ammo -= 1
				_store(); ammo_changed.emit(current, wdata[current].ammo, max_ammo(current))
				if feel: feel.on_fire(current, muzzle, dir, level(current), "")
			return ok
	return false

func _light(parent: Node3D, c: Color, e: float, r: float) -> void:
	if _lite_lights: return   # phones: no light per projectile (each one is extra work per pixel)
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; parent.add_child(l)

func _spawn(mesh: Mesh, mat: Material, pos: Vector3, dir: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = pos
	if dir.length() > 0.01: mi.global_basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	return mi

## Vesk's "hot, hot!" line when the blaster overheats (here and Dodger's bark poll): at most every 20 s, so a
## player riding the heat bar doesn't hear the same grumble every few seconds.
var heat_said := -99.0
func heat_bark(chance: float) -> void:
	var now := preload("res://scripts/level/f939/f939.gd").sec()
	if now - heat_said < 20.0 or randf() > chance or (Snd.voice_player and Snd.voice_player.playing): return
	heat_said = now
	Snd.bark("vesk", "overheat")

func _fire_lancer(muzzle: Vector3, dir: Vector3) -> bool:
	if overheated: return false
	var lv := level("arc_lancer")
	fired.arc_lancer = int(fired.get("arc_lancer", 0)) + 1
	cool = LANCER_INTERVAL - 0.008 * (lv - 1)
	var cold := Tune.on("lancer_cold") and heat <= 0.001   # Cold Start: the first bolt from a fully cool barrel
	var hot := Tune.on("lancer_hot") and heat > 0.5         # Hot Hands
	heat += (0.03 - 0.003 * (lv - 1)) * (0.75 if Tune.on("lancer_cool") else 1.0)
	if heat >= 1.0:
		if lv >= 5 and Tune.on("lancer_melt"): _meltdown(muzzle)   # Meltdown finisher: a nova instead of a jam
		else:
			heat = 1.0; overheated = true; Snd.play("overheat", -4, 0.0)
			heat_bark(0.3)
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.008).normalized()
	var v5 := lv >= 5
	var mi := _spawn(bolt_mesh, gold_mat if v5 else bolt_mat, muzzle, dir)
	if lv >= 3: mi.scale = Vector3(1.3, 1.0, 1.3)
	if cold: mi.scale *= 1.6
	_light(mi, Color(1, 0.85, 0.4) if v5 else Color(0.4, 0.95, 1), 1.5, 3.0)
	var lens := Tune.on("lancer_lens")   # Focus Lens: faster, harder far away
	bolts.append({ node = mi, vel = dir * (105.0 if lens else 75.0), life = 1.6, dmg = (LANCER_DMG + 0.15 * (lv - 1) + (0.1 if v5 else 0.0)) * (3.0 if cold else 1.0) * (1.3 if hot else 1.0),
		wpn = "arc_lancer", kind = "bolt", chain = v5, bounce = 1 if Tune.on("lancer_bounce") else 0, lens = lens, lo = muzzle })
	fire_kick = 0.55 + 0.05 * lv
	if feel: feel.on_fire("arc_lancer", muzzle, dir, lv, "", mi)
	else:
		FX.sparks(muzzle, Color(1, 0.85, 0.4) if v5 else Color(0.6, 0.98, 1.0), 4, 3.0)
		Snd.play("blaster", -9, 0.07, 0.0)
	return true

## Vent Lance: the heat leaves as one piercing lance. Hotter = harder (2.0 + 4 x heat), pierces 2 bots (3 at V3,
## 4 at V5) and, at V5, arcs on like the bolts.
func _vent_ok(held: float) -> bool:
	return not sec_off.has("arc_lancer") and current == "arc_lancer" and not overheated and heat >= VENT_MIN and held >= VENT_HOLD

func _fire_vent(muzzle: Vector3, dir: Vector3) -> bool:
	var lv := level("arc_lancer")
	var h := heat
	heat *= 0.2; cool = maxf(cool, 0.22)
	if lv >= 5 and Tune.on("lancer_rail"): return _sky_rail(muzzle, dir, h, lv)   # Sky Rail finisher
	var dirs := [dir]
	if Tune.on("lancer_twin"):   # Twin Lance: two lances in a V
		var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD
		dirs = [dir.rotated(up, deg_to_rad(5.0)), dir.rotated(up, deg_to_rad(-5.0))]
	var mi: MeshInstance3D = null
	for d in dirs:
		mi = _spawn(bolt_mesh, lance_mat, muzzle, d)
		mi.scale = Vector3(3.0, 2.4, 3.0)
		_light(mi, Color(0.7, 1.0, 1.0), 3.0, 4.0)
		bolts.append({ node = mi, vel = d * 105.0, life = 1.0, dmg = snappedf(2.0 + 4.0 * h + 0.3 * (lv - 1), 0.1),
			wpn = "arc_lancer", kind = "lance", pierce = 2 + (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0), chain = lv >= 5 })
	vents += 1
	fire_kick = 2.0
	FX.shake(0.3 + 0.2 * h)
	if feel: feel.on_fire("arc_lancer", muzzle, dir, lv, "vent", mi)
	else: Snd.play("blaster", -2, 0.0, 0.0, 0.7)
	Game.combat_event.emit("lance_vent", muzzle)
	return true

func _fire_scatter(muzzle: Vector3, dir: Vector3) -> bool:
	var lv := level("scatter_bloom")
	var v5 := lv >= 5
	cool = 0.72 - 0.04 * (lv - 1)
	bloom_shots += 1
	if v5 and Tune.on("bloom_sunflower"):   # Sunflower Slug finisher: one seed that bursts at the first bot
		_fire_seed(muzzle, dir, lv)
		if not sec_off.has("scatter_bloom"): _petal_punch(muzzle, dir, lv)
		return true
	var n := (14 if v5 else 7 + lv) + (2 if Tune.on("bloom_wide") else 0)   # Wide Petals
	var spread := deg_to_rad(9.0 - 0.5 * (lv - 1)) * (0.65 if Tune.on("bloom_choke") else 1.0) * (1.3 if Tune.on("bloom_wide") else 1.0)   # Choke Collar
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD)
	for i in n:
		# a flower pattern: an inner ring and an outer ring, a little jitter
		var ring := 0.45 if i % 2 == 0 else 1.0
		var a := float(i) / n * TAU + randf_range(-0.15, 0.15)
		var off := Vector2(cos(a), sin(a)) * spread * ring
		var d := (basis * Vector3(off.x, off.y, -1.0)).normalized()
		var mi := _spawn(pellet_mesh, gold_mat if v5 else pellet_mat, muzzle, d)
		bolts.append({ node = mi, vel = d * randf_range(52.0, 60.0), life = (0.36 + 0.02 * lv) * (1.3 if Tune.on("bloom_choke") else 1.0), dmg = 0.6 + 0.08 * (lv - 1),
			wpn = "scatter_bloom", kind = "pellet", pierce = (1 if v5 else 0) + (1 if Tune.on("bloom_thorn") else 0), o = muzzle, shot = bloom_shots })
		if feel: feel.trail(mi, "pellet", lv)
	if Tune.on("bloom_slug") and bloom_shots % 4 == 0:   # Seed Slug: every fourth shot
		var sm := _spawn(pellet_mesh, gold_mat, muzzle, dir); sm.scale = Vector3.ONE * 2.2
		bolts.append({ node = sm, vel = dir * 70.0, life = 0.7, dmg = 2.5 + 0.2 * (lv - 1), wpn = "scatter_bloom", kind = "pellet", pierce = 1, slug = true })
	var fl := _spawn(pellet_mesh, gold_mat if v5 else pellet_mat, muzzle, Vector3.ZERO); fl.scale = Vector3.ONE * G1061.BALL
	_light(fl, weapon_color("scatter_bloom"), 4.0, 5.0)
	var tw := fl.create_tween(); tw.tween_property(fl, "scale", Vector3.ONE * 0.1, 0.09); tw.tween_callback(fl.queue_free)
	FX.sparks(muzzle, weapon_color("scatter_bloom"), 14 if v5 else 8, 7.0)
	if v5: FX.ring(muzzle, GOLD, 0.35)
	if feel == null: Snd.play("scatter_fire", -4, 0.06, 0.0)
	FX.shake(0.25)
	fire_kick = 1.5 + 0.08 * lv
	if not sec_off.has("scatter_bloom"): _petal_punch(muzzle, dir, lv)
	W25.swat(self, muzzle, dir, lv)
	return true

## Petal Punch: bots right in front of the muzzle take an extra hit (1.5+, enough to crack plating) and are
## shoved back with a little hop, so the Bloom clears space when they crowd in. Bosses take the hit, not the shove.
var _punch_text_t := 0
func _petal_punch(muzzle: Vector3, dir: Vector3, lv: int) -> void:
	var reach := (3.4 + 0.25 * (lv - 1)) * (1.5 if Tune.on("bloom_reach") else 1.0)   # Long Punch
	var flat := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.05 else Vector3.FORWARD
	var n := 0
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var boss: bool = t.is_in_group("boss")
		var c: Vector3 = t.center()
		var d := c - muzzle
		var l := d.length()
		if l > reach + (2.0 if boss else 0.0): continue
		if l > 0.4 and d.normalized().dot(dir) < 0.55: continue
		var push := Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.1 else flat
		src = "punch"; _hit(t, (1.0 if boss else 1.5 + 0.25 * (lv - 1)), c, push, "scatter_bloom"); src = ""
		if not boss and not t.dead and t.has_method("knock"): t.knock(push * (2.6 + 0.3 * lv) + Vector3(0, 0.9, 0))
		if Tune.on("bloom_bouquet"): _bouquet(t, c, lv)
		if Tune.on("bloom_reload"): add_ammo("scatter_bloom", 1)   # Punch Reload
		n += 1
		if n >= (6 if Tune.on("bloom_reach") else 4): break
	if n == 0: return
	punches += 1
	FX.ring(muzzle + flat * 1.2 - Vector3(0, 0.5, 0), weapon_color("scatter_bloom"), 0.55)
	FX.stop(0.035)
	FX.shake(0.45)
	Snd.play("scatter_punch", -1, 0.05, 0.0, 0.9)
	var now := Time.get_ticks_msec()
	if now - _punch_text_t > 1600:
		_punch_text_t = now
		float_text(muzzle + flat * 1.6 + Vector3(0, 0.4, 0), "PETAL PUNCH!", weapon_color("scatter_bloom").lightened(0.3), 38)
	Game.combat_event.emit("petal_punch", muzzle)

## Bouquet (signature mod): a punched bot bursts a ring of 5 petals outward into its friends.
func _bouquet(t: Node, c: Vector3, lv: int) -> void:
	var ex: Array = []
	if t is CollisionObject3D: ex.append((t as CollisionObject3D).get_rid())
	for k in 5:
		var a := k * TAU / 5.0 + randf() * 0.4
		var d := Vector3(cos(a), 0.08, sin(a)).normalized()
		var mi := _spawn(pellet_mesh, gold_mat, c + d * 0.6, d)
		bolts.append({ node = mi, vel = d * 34.0, life = 0.3, dmg = 0.6 + 0.08 * (lv - 1), wpn = "scatter_bloom", kind = "pellet",
			pierce = 0, o = c, exclude = ex })
	FX.sparks(c, Color(1.0, 0.6, 0.8), 10, 4.0)

func _fire_lobber(muzzle: Vector3, aim_point: Vector3, dir: Vector3) -> bool:
	var lv := level("thump_lobber")
	cool = 0.85 - 0.04 * (lv - 1) + (0.15 if Tune.on("lobber_heavy") else 0.0)
	if lv >= 5 and Tune.on("lobber_mega"): cool *= 1.6   # Mega Thump: one huge bomb, slow reload
	var lob := 24.0 * (1.1 if Tune.on("lobber_long") else 1.0)   # Long Lob: ~20% more range (range goes with speed squared)
	var vel := _lob_velocity(muzzle, aim_point, lob, 22.0)
	if vel == Vector3.ZERO:
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		vel = (flat * cos(0.6) + Vector3.UP * sin(0.6)) * lob
	_spawn_bomb(muzzle, vel, lv, false)
	FX.sparks(muzzle, weapon_color("thump_lobber"), 6, 3.0)
	FX.puff(muzzle, Color(0.8, 0.95, 0.8))
	if feel == null: Snd.play("lobber_fire", -3, 0.08, 0.0)
	fire_kick = 1.25 + 0.05 * lv
	return true

## Airburst: a fresh press of fire while a big bomb is in the air sets the newest one off right there, with
## a wider blast (x1.25): for hornets, bots behind cover and bots that dodge the bounce.
func _airburst() -> bool:
	if sec_off.has("thump_lobber"): return false
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		if b.kind != "bomb" or b.small or not is_instance_valid(b.node): continue
		if 1.6 - float(b.life) < 0.12: continue
		var pos: Vector3 = b.node.global_position
		b.radius = float(b.radius) * 1.25
		var sa: Array = []
		src = "airburst"; _bomb_burst(b, pos, sa); src = ""
		for s in sa: _spawn_bomb(s[0], s[1], s[2], true)
		if Tune.on("lobber_mother"):   # Mother Thump: four bomblets rain down
			for k in 4:
				var a := k * TAU / 4.0 + randf() * 0.6
				_spawn_bomb(pos, Vector3(cos(a) * 4.5, 3.0, sin(a) * 4.5), int(b.lv), true)
		b.node.queue_free(); bolts.remove_at(i)
		cool = maxf(cool, 0.2)
		airbursts += 1
		FX.ring(pos, weapon_color("thump_lobber").lightened(0.3), 1.2)
		Snd.at("lobber_airburst" if Snd.has_sound("lobber_airburst") else "explode_small", pos, 0, 0.08, 0.0)
		float_text(pos + Vector3(0, 0.8, 0), "AIRBURST!", weapon_color("thump_lobber").lightened(0.3), 40)
		Game.combat_event.emit("airburst", pos)
		return true
	return false

## True while a big lobber bomb is in the air (the reticle offers the airburst).
func bomb_in_flight() -> bool:
	for b in bolts:
		if b.kind == "bomb" and not b.small and 1.6 - float(b.life) >= 0.12: return true
	return false

func _spawn_bomb(pos: Vector3, vel: Vector3, lv: int, small: bool) -> void:
	var mi := _spawn(bomb_mesh, bomb_mat, pos, Vector3.ZERO)
	if small: mi.scale = Vector3.ONE * 0.6
	elif lv > 1: mi.scale = Vector3.ONE * (1.0 + 0.06 * (lv - 1))   # each level's bomb is a bit chunkier
	var bm := MeshInstance3D.new(); bm.mesh = bomb_band; bm.material_override = gold_mat if lv >= 5 else bomb_glow; mi.add_child(bm)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light(mi, weapon_color("thump_lobber"), 1.2, 3.0)
	X59.bomb_trail(mi)
	var xb := not small and Tune.on("lobber_bounce")   # Extra Bounce
	var hv := not small and Tune.on("lobber_heavy")    # Heavy Shell
	var pin := small and lv >= 5 and Tune.on("lobber_pinball")   # Pinball Party finisher
	var trk: Node3D = _tracker_pick(pos) if small and lv >= 5 and Tune.on("lobber_tracker") else null   # Tracker Pops finisher
	if hv: mi.scale *= 1.2
	if lv >= 5 and not small and Tune.on("lobber_mega"): mi.scale *= 1.6
	bolts.append({ node = mi, vel = vel, life = (1.8 if pin or trk else 0.9) if small else 1.6, dmg = (2.0 if small else (4.0 + 0.6 * (lv - 1)) * (1.2 if hv else 1.0)),
		wpn = "thump_lobber", kind = "bomb", radius = (2.2 if small else (3.2 + 0.3 * (lv - 1)) * (1.15 if xb else 1.0) * (1.3 if hv else 1.0)), bounces = 3 if pin else (2 if xb else 1), lv = lv, small = small,
		home = (not small and Tune.on("lobber_homing")) or trk != null, trk = trk, pin = pin,
		spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)) })

## Launch velocity (speed `v`, gravity `g`) that lands on `to`; the low arc. ZERO when out of reach.
func _lob_velocity(from: Vector3, to: Vector3, v: float, g: float) -> Vector3:
	var d := to - from
	var flat := Vector2(d.x, d.z)
	var x := flat.length()
	if x < 0.5: return Vector3.ZERO
	var y := d.y
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0: return Vector3.ZERO
	var ang := atan((v * v - sqrt(disc)) / (g * x))
	var h := flat.normalized()
	return Vector3(h.x * cos(ang), sin(ang), h.y * cos(ang)) * v

func _fire_seeker(muzzle: Vector3, dir: Vector3) -> bool:
	var lv := level("seeker_hive")
	var v5 := lv >= 5
	cool = 0.6 - 0.03 * (lv - 1)
	var n: int = [2, 3, 3, 4, 6][lv - 1] + (2 if Tune.on("hive_brood") else 0)   # Bigger Brood
	var side := Vector3.UP.cross(dir).normalized()
	hive_hold = 0.0; locks.clear(); hive_first = false
	fire_kick = 0.8 + 0.05 * lv
	for i in n:
		var a := (float(i) / n - 0.5) * 1.6
		var d := (dir + side * sin(a) * 0.9 + Vector3.UP * (0.35 + 0.2 * cos(a * 3.0))).normalized()
		var mi := _spawn(drone_mesh, gold_mat if v5 else drone_mat, muzzle + d * 0.2, d)
		_light(mi, weapon_color("seeker_hive"), 0.9, 2.5)
		bolts.append({ node = mi, vel = d * 16.0, life = 3.2, dmg = (1.3 + 0.15 * (lv - 1)) * (1.25 if Tune.on("hive_sting") else 1.0), wpn = "seeker_hive", kind = "seeker",
			target = _seek_target(muzzle + dir * 6.0, dir, 40.0, []), t = 0.0, retarget = 1 if v5 else 0, wob = randf() * TAU, o = muzzle })
		if feel: feel.trail(mi, "seeker", lv)
	FX.sparks(muzzle, weapon_color("seeker_hive"), 6, 3.0)
	if feel == null: Snd.play("seeker_fire", -5, 0.1, 0.0)
	return true

## Hive Lock. Returns -1 to let the normal volley code run (the first press, empty, or no secondary), 0 for
## "no shot this frame" and 1 when a locked volley went out. Holding past LOCK_START paints a lock every
## ~0.2 s on the bot nearest the crosshair (in sight, within 45 m; a bot can carry 2). Letting go, a full
## set held for 0.3 s, or 1 s without a new lock sends one drone per lock (x1.35 damage, sharper homing) for
## one round. Held with nothing to lock for 0.9 s, it falls back to a plain volley, so holding still fights.
func _hive_lock(dt: float, want: bool, pressed: bool, released: bool, muzzle: Vector3, dir: Vector3) -> int:
	if sec_off.has("seeker_hive") or wdata["seeker_hive"].ammo <= 0:
		locks.clear(); return -1
	locks = locks.filter(func(t): return is_instance_valid(t) and not t.dead)
	if pressed:
		locks.clear(); hive_hold = 0.0; hive_first = true
		return -1
	if want and hive_first: return -1
	if released:
		var fired := _fire_locked(muzzle, dir) if not locks.is_empty() else false
		locks.clear(); hive_hold = 0.0
		return 1 if fired else 0
	if not want: return 0
	hive_hold += dt
	if hive_hold < LOCK_START: return 0
	var lv := level("seeker_hive")
	var mx: int = LOCK_MAX[lv - 1] + (2 if Tune.on("hive_stack") else 0)   # Lock Stack
	lock_t -= dt
	lock_idle += dt
	if locks.size() < mx and lock_t <= 0.0:
		lock_t = W25.paint_time(lv) * (0.5 if Tune.on("hive_quick") else 1.0)   # Quick Hatch
		var t := _lock_pick(muzzle, dir)
		if t:
			locks.append(t); lock_idle = 0.0
			if locks.size() >= mx:
				lock_full_t = 0.0
				Snd.play("hive_lock_full" if Snd.has_sound("hive_lock_full") else "ui_select", -4, 0.0, 0.0)
			else: Snd.play("hive_lock" if Snd.has_sound("hive_lock") else "ui_move", -6, 0.0, 0.0, 1.0 + 0.07 * locks.size())
	if locks.size() >= mx: lock_full_t += dt
	if not locks.is_empty() and (lock_full_t >= 0.3 and locks.size() >= mx or lock_idle >= 1.0):
		var fired := _fire_locked(muzzle, dir)
		locks.clear(); hive_hold = 0.0
		return 1 if fired else 0
	if locks.is_empty() and hive_hold >= LOCK_START + 0.9: return -1   # nothing to lock: plain volleys
	return 0

func _lock_pick(muzzle: Vector3, dir: Vector3) -> Node3D:
	var best: Node3D = null
	var bs := INF
	var space := get_world_3d().direct_space_state
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var n := locks.count(t)
		if n >= (3 if Tune.on("hive_stack") else 2): continue
		var c: Vector3 = t.center()
		var d := c - muzzle
		var l := d.length()
		if l > 45.0 or l < 0.5: continue
		var ang := acos(clampf(d.normalized().dot(dir), -1.0, 1.0))
		var allow := 0.17 + atan(1.2 / l)    # ~10 degrees, wider up close
		if ang > allow: continue
		var s := ang + n * 0.5          # a fresh bot beats a second lock on the same one
		if s >= bs: continue
		var q := PhysicsRayQueryParameters3D.create(muzzle, c, 1)
		if player: q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty(): continue
		bs = s; best = t
	return best

func _fire_locked(muzzle: Vector3, dir: Vector3) -> bool:
	if locks.is_empty() or wdata["seeker_hive"].ammo <= 0: return false
	var lv := level("seeker_hive")
	var v5 := lv >= 5
	var side := Vector3.UP.cross(dir).normalized()
	var n := locks.size()
	for i in n:
		var a := (float(i) / maxf(1.0, n - 1) - 0.5) * 2.0 if n > 1 else 0.0
		var d := (dir + side * a * 0.8 + Vector3.UP * (0.45 + 0.15 * absf(a))).normalized()
		var mi := _spawn(drone_mesh, gold_mat if v5 else drone_mat, muzzle + d * 0.2, d)
		mi.scale = Vector3.ONE * 1.25
		bolts.append({ node = mi, vel = d * 18.0, life = 3.6, dmg = snappedf((1.3 + 0.15 * (lv - 1)) * W25.lock_mult() * (1.25 if Tune.on("hive_sting") else 1.0), 0.1), wpn = "seeker_hive", kind = "seeker",
			target = locks[i], t = 0.0, retarget = 1 if v5 else 0, wob = randf() * TAU, locked = true, o = muzzle })
		if feel: feel.trail(mi, "seeker", lv)
	wdata["seeker_hive"].ammo -= W25.locked_cost(n, wdata["seeker_hive"].ammo)
	_store(); ammo_changed.emit("seeker_hive", wdata["seeker_hive"].ammo, max_ammo("seeker_hive"))
	cool = maxf(cool, 0.4)
	locked_volleys += 1
	fire_kick = 1.3
	FX.sparks(muzzle, weapon_color("seeker_hive"), 10, 4.0)
	if feel: feel.on_fire("seeker_hive", muzzle, dir, lv, "locked")
	else: Snd.play("seeker_fire", -2, 0.05, 0.0)
	Game.combat_event.emit("hive_lock", muzzle)
	return true

## What the HUD shows about the held weapon's secondary: name, how-to, and its live state
## (ready: the move would go off now; frac: charge 0..1; count/max: Hive Lock's locks).
func secondary_state() -> Dictionary:
	var id := current
	var st := { id = id, name = SECONDARY[id].name, how = SECONDARY[id].how, on = not sec_off.has(id), ready = false, frac = 0.0, count = 0, max = 0 }
	if not st.on: return st
	match id:
		"arc_lancer":
			st.frac = clampf(heat / VENT_MIN, 0.0, 1.0) if not overheated else 0.0
			st.ready = not overheated and heat >= VENT_MIN and fire_held >= VENT_HOLD
		"scatter_bloom":
			st.ready = wdata[id].ammo > 0 and _punch_in_reach()
		"thump_lobber":
			st.ready = bomb_in_flight()
		"seeker_hive":
			st.count = locks.size(); st.max = LOCK_MAX[level(id) - 1] + (2 if Tune.on("hive_stack") else 0)
			st.ready = st.count > 0
			st.frac = float(st.count) / st.max
	return st

func _punch_in_reach() -> bool:
	if player == null: return false
	var reach := 3.4 + 0.25 * (level("scatter_bloom") - 1) + 0.6
	var f := Vector3(sin(player.face_yaw), 0, cos(player.face_yaw))
	for t in get_tree().get_nodes_in_group("bots"):
		if t.dead: continue
		var d: Vector3 = (t.center() as Vector3) - player.global_position - Vector3(0, 1.0, 0)
		if d.length() < reach and Vector3(d.x, 0, d.z).normalized().dot(f) > 0.4: return true
	return false

func _seek_target(origin: Vector3, dir: Vector3, max_d: float, skip: Array) -> Node3D:
	var best: Node3D = null
	var bs := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t in skip or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var c: Vector3 = t.center()
		var d := c - origin
		var dist := d.length()
		if dist > max_d: continue
		var facing := d.normalized().dot(dir) if dist > 0.1 else 1.0
		if facing < -0.2: continue
		var s := dist * (2.0 - facing)
		if s < bs: bs = s; best = t
	return best

## Applies weapon damage to a target: hit marker, damage number and weapon XP on a kill.
func _hit(t: Node, dmg: float, point: Vector3, dir: Vector3, wpn: String) -> bool:
	if t == null or t.dead: return false
	var was_bot: bool = t.is_in_group("bots") or t.is_in_group("boss")
	var now_ms := preload("res://scripts/level/f939/f939.gd").ms()
	if int(t.get_meta("cling_ms", 0)) > now_ms: dmg = snappedf(dmg * 1.2, 0.1)   # Static Cling: charged bots take more
	var base := dmg
	dmg = C24.cash_in(t, dmg, true)     # combat24: a rattled bot takes blaster hits harder
	var kill: bool = t.damage(dmg, point, dir)
	hit_marker.emit(kill)
	if was_bot: X59.bot_hit(point, dir, kill)   # fx59: small hit pop
	if not t.is_in_group("crate") and not t.is_in_group("switches") and not _no_number(t): damage_number(point, dmg, kill, dmg > base)
	if kill and was_bot: _add_xp(wpn, 10 if t.is_in_group("boss") else 1)
	if not kill and was_bot and wpn == "arc_lancer" and Tune.on("lancer_cling") and is_instance_valid(t):
		if int(t.get_meta("cling_ms", 0)) < now_ms: FX.sparks(point, Color(0.6, 0.95, 1.0), 5, 2.5)
		t.set_meta("cling_ms", now_ms + 2000)
	return kill

## A bot that just shrugged a hit off (armour glance or crack) shows its own word instead of a number.
func _no_number(t: Node) -> bool:
	var f = t.get("no_number_frame")
	return f != null and int(f) == Engine.get_physics_frames()

func _target_of(col: Object) -> Node:
	if not (col is Node): return null
	if col.is_in_group("targets"): return col
	if col.has_meta("owner"): return col.get_meta("owner")
	var p: Node = col.get_parent()
	for i in 3:
		if p == null or p == self: return null
		if p.is_in_group("targets"): return p
		p = p.get_parent()
	return null

func _explode(pos: Vector3, radius: float, dmg: float, wpn: String, scale := 1.0) -> void:
	Game.combat_event.emit("blast", pos)   # Dodger ducks if it is close (dodger_life.gd)
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead: continue
		var c: Vector3 = t.center()
		var d := c.distance_to(pos)
		if t.is_in_group("boss"): d = Vector2(t.global_position.x - pos.x, t.global_position.z - pos.z).length() - 2.0
		if d < radius:
			var f := lerpf(1.0, 0.5, clampf(d / radius, 0, 1))
			_hit(t, snappedf(dmg * f, 0.1), c, (c - pos).normalized(), wpn)
	FX.explosion(pos, scale)
	if wpn == "thump_lobber": Snd.at("lobber_explode", pos, -2 if scale >= 1.0 else -7, 0.1, 0.03)
	FX.shake(0.7 * scale)
	Snd.at("explode_small" if scale < 1.0 else "explode_big", pos, -1, 0.1, 0.0)

## lance465: the basis that lays bolt_mesh (a 1 m capsule along its local Y) from a to b, `w` times as thick. The scale
## goes on the bolt's own axes (scaled_local): Basis.scaled() scales along the world axes, which bent a level beam off
## its line and drew it at the wrong length (the lance also divided the length by 0.6, for a 1 m mesh). Checked by
## `--lance465-check` (lance465_check.gd: the drawn ends land on a and b).
static func beam_basis(a: Vector3, b: Vector3, w: float) -> Basis:
	return Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled_local(Vector3(w, a.distance_to(b), w))

const G997 := preload("res://scripts/level/g997/g997.gd")
func _arc_line(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = bolt_mesh; mi.material_override = gold_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = (a + b) * 0.5
	mi.global_basis = beam_basis(a, b, 0.6)   # lance465
	if G997.ON: mi.material_override = G997.arc(); mi.global_basis = beam_basis(a, b, G997.WIDE)     # g997: a crooked spark
	var tw := mi.create_tween(); tw.tween_interval(0.07); tw.tween_callback(mi.queue_free)

## Wrench swing. `step` is the combo step: 1 and 2 are quick swings in front, 3 is a spinning finisher
## that hits all round, a little harder and further.
## melee330: `only` (the sweep's targets this frame) skips the reach / half-plane test; callers without it are as before
func melee(origin: Vector3, facing: Vector3, step := 1, only = null) -> bool:
	var any := false
	var fin := step >= 3
	var wk: Dictionary = preload("res://scripts/player/wrench_kit.gd").stats()   # melee202: wrench parts
	var reach: float = (3.2 if fin else 2.6) + wk.reach
	var hit_bot := false
	if M330.logger: M330.logger.on_contact(origin, facing, step)
	for t in get_tree().get_nodes_in_group("targets") if only == null else only:
		if t.dead: continue
		var c: Vector3 = t.center()
		var d := c - origin
		var dy := d.y - 0.8
		d.y = 0
		if only != null or (d.length() < reach and absf(dy) < 1.8 and (fin or d.length() < 0.8 or d.normalized().dot(facing) > -0.1)):
			var push := facing if not fin or d.length() < 0.1 else d.normalized()
			src = "finisher" if fin else "wrench"
			t.damage(((4.0 if fin else 3.0) if t.is_in_group("boss") else (3.0 if fin else 2.0)) * wk.dmg, c, push)
			src = ""
			if M330.logger: M330.logger.on_landed(t)
			if not t.dead: C24.on_wrench_hit(t, fin)
			FX.sparks(W455.spark_at(t, c) if only != null and W455.ON else c, Color(1, 0.95, 0.7), 22 if fin else 16, 7 if fin else 6)   # wrench455: sparks where the wrench meets it
			any = true; hit_bot = hit_bot or not t.is_in_group("crate")
	if fin and only == null: FX.ring(origin + Vector3(0, 0.1, 0), Color(1, 0.85, 0.45), 0.8)
	if any:
		FX.stop(0.09 if fin else 0.05); FX.shake(0.8 if fin else 0.45)
		Snd.play("melee_hit", 0 if fin else -2, 0.08, 0.0)
		if wrench_dash and player and hit_bot: player.dash_cd = 0.0
		if hit_bot: C24.on_swing_connect(self)
	else: preload("res://scripts/level/impactfx336/impactfx336.gd").wrench(origin, facing, fin)   # impactfx336: the wrench knocks on scenery
	return any

## Vesk's air slam landing: everything on the ground within reach takes a knock outward.
const SLAM_R := 3.8
func slam_wave(origin: Vector3) -> bool:
	var any := false
	var wdmg: float = preload("res://scripts/player/wrench_kit.gd").stats().dmg   # melee202
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead: continue
		var c: Vector3 = t.center()
		var d := c - origin
		if absf(d.y - 0.6) > 1.6: continue
		d.y = 0
		var l := d.length()
		if l > SLAM_R: continue
		var out := d / l if l > 0.1 else Vector3.FORWARD
		var dmg: float = (2.0 if t.is_in_group("boss") else lerpf(3.0, 2.0, l / SLAM_R)) * wdmg
		src = "slam"; t.damage(dmg, c, out); src = ""
		if not t.dead: C24.on_wrench_hit(t, true)
		if not _no_number(t): damage_number(c, dmg, t.dead)
		any = true
	if any: C24.on_swing_connect(self)
	FX.ring(origin + Vector3(0, 0.1, 0), Color(1, 0.8, 0.4), 1.1)
	FX.puff(origin + Vector3(0, 0.2, 0), Color(0.8, 0.75, 0.65))
	FX.sparks(origin + Vector3(0, 0.2, 0), Color(1, 0.9, 0.6), 18, 6)
	FX.shake(1.0 if any else 0.7)
	if any: FX.stop(0.07)
	# (audio20: the slam's own wrench-into-deck impact over a softer landing thud, art/sfx_audio20.py)
	if Snd.has_sound("slam_impact"):
		Snd.play("slam_impact", -1, 0.05, 0.0); Snd.play("land", -3); Snd.play("melee_hit", -2 if any else -9, 0.08, 0.0)
	else: Snd.play("land", 2); Snd.play("melee_hit", 0 if any else -6, 0.08, 0.0)
	Game.slam_landed.emit(any)
	return any

func nearest_target(origin: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate"): continue
		var c: Vector3 = t.center()
		var d := Vector2(c.x - origin.x, c.z - origin.z).length()
		if d < bd and absf(c.y - origin.y - 0.8) < 2.0: bd = d; best = t
	return best

# ---------- bots' shots ----------
## Attack turns: at most MAX_AIMERS bots wind up a shot at once, shots are spaced by SHOT_GAP, and a bot
## out of view waits its turn (up to OFFSCREEN_WAIT) so fights read clearly and Vesk isn't shot from
## behind by a pile of bots firing on the same beat. Bosses don't ask.
const MAX_AIMERS := 2
const SHOT_GAP := 0.4
const OFFSCREEN_WAIT := 2.5
var aimers := {}          # instance id -> msec the turn ends
var aim_wait := {}        # instance id -> msec it first asked
var last_shot_ms := -10000
var no_turns := false

func claim_aim(who: Node3D, dur: float) -> bool:
	if no_turns: return true
	var now := preload("res://scripts/level/f939/f939.gd").ms()
	var id := who.get_instance_id()
	for k in aimers.keys():
		if aimers[k] < now or not is_instance_id_valid(k): aimers.erase(k)
	if aim_wait.size() > 32:
		for k in aim_wait.keys(): if not is_instance_id_valid(k): aim_wait.erase(k)
	if aimers.has(id): return true
	if not aim_wait.has(id): aim_wait[id] = now
	var waited: float = (now - aim_wait[id]) / 1000.0
	# low on hull: one shooter at a time, so a bad moment can be fought out of instead of piling on
	var d := diff()
	var gap := int(SHOT_GAP * float(d.gap) * G38Curve.gap() * 1000.0)
	var cap := 1 if hull <= 2 else G38Curve.aimers(int(d.aimers))
	var ok := aimers.size() < cap and now - last_shot_ms > gap
	var ends := now + int(dur * 1000.0)
	for k in aimers: if absi(aimers[k] - ends) < gap: ok = false   # would fire on the same beat
	if ok and waited < OFFSCREEN_WAIT * Crew194.offscreen_mul():   # crew194: longer in the first fights
		var cam := get_viewport().get_camera_3d()
		if cam and not cam.is_position_in_frustum(who.global_position): ok = false
	if not ok: return false
	aim_wait.erase(id)
	aimers[id] = now + int(dur * 1000.0)
	return true

## True while `who` holds an aim turn (winding up a shot), for the HUD's off-screen warning.
func is_aiming(who: Node) -> bool:
	var id := who.get_instance_id()
	return aimers.has(id) and aimers[id] >= preload("res://scripts/level/f939/f939.gd").ms()

func enemy_shot(from: Vector3, to: Vector3) -> void:
	var dir := (to - from).normalized()
	var mi := MeshInstance3D.new(); mi.mesh = bolt_mesh; mi.material_override = shot_mat
	mi.scale = Vector3(1.4, 0.7, 1.4)
	add_child(mi); mi.global_position = from
	mi.global_basis = Basis(Quaternion(Vector3.UP, dir)).scaled(Vector3(1.4, 0.7, 1.4))
	if not _lite_lights:   # phones: no light per shot
		var l := OmniLight3D.new(); l.light_color = Color(1, 0.3, 0.2); l.light_energy = 2.0; l.omni_range = 3.5; mi.add_child(l)
	X59.dress_shot(mi)   # fx59: outline, white-hot core and tail so shots read on every area's colours
	shots.append({ node = mi, vel = dir * 17.0, life = 3.0 })
	shots_fired += 1
	last_shot_ms = preload("res://scripts/level/f939/f939.gd").ms(); if OS.get_cmdline_user_args().has("--shot-log"): print("[shot] t=%.2f aimers %d" % [last_shot_ms / 1000.0, aimers.size()])
	Snd.at("hornet_shot", from, -4, 0.1, 0.02)

## Sends an enemy shot back, homing on the nearest bot in front of Vesk (or straight back).
var parry_mat: StandardMaterial3D
func _parry(s: Dictionary, at: Vector3) -> void:
	s.reflected = true; s.life = 2.0
	var back: Vector3 = -(s.vel as Vector3).normalized()
	var best: Node3D = null
	var bd := 30.0
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate"): continue
		var d: Vector3 = (t.center() as Vector3) - at
		var l := d.length()
		if l < bd and d.normalized().dot(back) > 0.3: bd = l; best = t
	var dir := ((best.center() as Vector3) - at).normalized() if best else back
	s.vel = dir * 30.0
	if parry_mat == null: parry_mat = _glow(Color(1.0, 0.55, 0.08), 3.5)
	s.node.material_override = parry_mat
	s.node.global_basis = Basis(Quaternion(Vector3.UP, dir)).scaled(Vector3(1.4, 0.9, 1.4))
	FX.sparks(at, Color(1, 0.95, 0.6), 16, 6); FX.ring(at, Color(1, 0.85, 0.4), 0.4)
	FX.stop(0.06); FX.shake(0.4)
	Snd.play("melee_hit", 0, 0.05, 0.0, 1.25)
	float_text(at + Vector3(0, 0.5, 0), "PARRY", Color(1.0, 0.85, 0.35), 40)
	Game.shot_parried.emit()

func _close_call() -> void:
	FX.slow(0.3, 0.35)
	player.dash_cd = 0.0
	invuln = maxf(invuln, 0.35)
	FX.ring(player.global_position + Vector3(0, 0.15, 0), Color(0.45, 0.85, 1.0), 0.7)
	float_text(player.global_position + Vector3(0, 1.6, 0), "CLOSE CALL", Color(0.55, 0.9, 1.0), 40)
	Snd.play("dash", -1, 0.0, 0.0, 0.7)
	Game.close_call.emit()

func hurt_player(n: int, from = null, force := false) -> void:
	if (invuln > 0.0 and not force) or hull <= 0: return
	if Engine.has_meta("et_log"): print("[hurt-src] ", get_stack().slice(1, 3).map(func(f): return "%s:%d" % [f.function, f.line]))
	var d := diff()
	# gentle38: the level's difficulty curve scales enemy hits (not forced ones: falls, set-piece knocks)
	var mult: float = float(d.dmg) * (1.0 if force else G38Curve.dmg())
	if mult != 1.0:
		var f: float = n * mult + dmg_carry
		n = int(floor(f)); dmg_carry = f - n
	if Engine.has_meta("et_log"): print("[dmg] %d (%s) hull %d -> %d" % [n, d.name, hull, hull - n])
	dmg_taken += n
	hull -= n; invuln = 0.9; Snd.play("hurt", -2); Game.player_hurt.emit(hull)
	if from is Vector3: Game.player_hit_from.emit(H495.where(from))   # hurt495
	if hull <= 2: Snd.bark("dodger", "low", 0.6)
	else: Snd.bark("vesk", "hurt", 0.35)
	FX.shake(1.0)
	hull_changed.emit(hull, false)
	if from != null and player:
		var k: Vector3 = (player.global_position - from); k.y = 0
		player.velocity += K318.push(player, k.normalized() * 6.0, "hit", from)   # knock318
	if hull <= 0:
		hull = 0
		if preload("res://scripts/level/f885/f885.gd").patched(): return     # f885: knocked out under a cutscene
		if Game.player_downed.get_connections().is_empty(): revive()
		else: Game.player_downed.emit()

func diff() -> Dictionary:
	return DIFF[clampi(Game.difficulty, 0, DIFF.size() - 1)]

const F790 := preload("res://scripts/level/f790/f790.gd")
## Re-reads Game.difficulty: resizes the hull (a bigger hull adds the extra cells, a smaller one trims).
func apply_difficulty() -> void:
	var want: int = diff().hull + hull_bonus
	if want == max_hull: return
	var old := max_hull
	max_hull = want
	if hull > 0: hull = F790.hull(self, old, want) if F790.ON else clampi(hull + (want - old if want > old else 0), 1, max_hull)
	dmg_carry = 0.0
	hull_changed.emit(hull, true)

## Back on your feet at the last checkpoint with a full hull.
func revive() -> void:
	F790.settled(self)
	hull = max_hull; invuln = 1.5; dmg_carry = 0.0
	hull_changed.emit(hull, true)
	if player: player.respawn()

func heal(n: int) -> void:
	hull = mini(max_hull, hull + n); hull_changed.emit(hull, true)
	if hull == max_hull: F790.settled(self)

# ---------- sprockets, repair cells and ammo ----------
func drop_nuts(pos: Vector3, n: int) -> void:
	for i in n:
		var mi := MeshInstance3D.new(); mi.mesh = nut_mesh; mi.material_override = nut_mat
		add_child(mi); mi.global_position = pos
		if no_nut_juice:
			pickups.append({ node = mi, vel = Vector3(randf_range(-3, 3), randf_range(4, 8), randf_range(-3, 3)), t = 0.0, kind = "nut", spin = Vector3(randf_range(-8, 8), randf_range(-8, 8), 0) })
			continue
		# a fountain: they spray out in a ring, bounce, then stream in to Vesk one after another
		var a := TAU * float(i) / maxf(1.0, n) + randf_range(-0.4, 0.4)
		var sp := randf_range(2.2, 4.2)
		pickups.append({ node = mi, vel = Vector3(cos(a) * sp, randf_range(6, 9.5), sin(a) * sp), t = 0.0, kind = "nut",
			spin = Vector3(randf_range(-10, 10), randf_range(-10, 10), 0), pull = 0.55 + float(i) * 0.06 + randf_range(0.0, 0.15)})

const P505 := preload("res://scripts/level/pick505/pick505.gd")
const G1061 := preload("res://scripts/level/g1061/g1061.gd")
var _cell_mesh: Mesh
var _ammo_cap: CylinderMesh
func drop_cell(pos: Vector3) -> void:
	if _cell_mesh == null: var pm := PrismMesh.new(); pm.size = Vector3(0.35, 0.35, 0.35); _cell_mesh = P505.cell() if P505.ON else pm   # built once, shared
	var mi := MeshInstance3D.new(); mi.mesh = _cell_mesh; mi.material_override = cell_mat
	if P505.ON: P505.cell_frame(mi)
	add_child(mi); mi.global_position = pos
	pickups.append({ node = mi, vel = Vector3(randf_range(-1, 1), 5, randf_range(-1, 1)), t = 0.0, kind = "cell", spin = Vector3(0, 3, 0) })

## An ammo canister: refills part of the emptiest owned weapon. Skipped when nothing needs ammo.
func drop_ammo(pos: Vector3) -> void:
	if neediest_weapon() == "": return
	var mi := MeshInstance3D.new(); mi.mesh = ammo_mesh; mi.material_override = ammo_mat
	if _ammo_cap == null: _ammo_cap = CylinderMesh.new(); _ammo_cap.top_radius = 0.08; _ammo_cap.bottom_radius = 0.08; _ammo_cap.height = 0.26
	var cm := MeshInstance3D.new(); cm.mesh = _ammo_cap; cm.material_override = gold_mat; cm.rotation.z = PI / 2; mi.add_child(cm)
	if P505.ON: cm.mesh = P505.ammo_caps(); cm.rotation.z = 0.0; cm.material_override = nut_mat
	add_child(mi); mi.global_position = pos
	pickups.append({ node = mi, vel = Vector3(randf_range(-1.5, 1.5), 5.5, randf_range(-1.5, 1.5)), t = 0.0, kind = "ammo", spin = Vector3(0, 4, 0) })

func _collect_ammo() -> void:
	var id := neediest_weapon()
	if id == "": Game.add_nuts(5); return
	var got := add_ammo(id, maxi(2, int(ceil(max_ammo(id) * 0.3))))
	if got > 0 and Game.hud and Game.hud.has_method("toast_small"):
		Game.hud.toast_small("+%d %s AMMO" % [got, WEAPONS[id].name], weapon_color(id))

## A short word that rises and fades over a spot (same style as the damage numbers).
func float_text(pos: Vector3, text: String, color: Color, size := 44) -> void:
	var l := Label3D.new()
	l.text = text; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.font_size = size; l.outline_size = 12; l.modulate = color; l.pixel_size = 0.006
	add_child(l); l.global_position = pos
	I674.popped(l, true)
	var tw := create_tween().set_parallel().set_ignore_time_scale(true)
	tw.tween_property(l, "global_position", pos + Vector3(0, 0.8, 0), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)

## `hot`: a hit on a rattled bot (combat24): an amber number, a size up.
func damage_number(pos: Vector3, amount: float, kill: bool, hot := false) -> void:
	var l := Label3D.new()
	l.text = str(snappedf(amount, 0.1)).trim_suffix(".0")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64 if kill else (52 if hot else 44)
	l.outline_size = 12
	l.modulate = Color(1, 0.85, 0.3) if kill else (Color(1.0, 0.62, 0.22) if hot else Color(1, 1, 1))
	l.pixel_size = 0.006
	add_child(l); l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.4, randf_range(-0.3, 0.3))
	I674.popped(l, false)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "global_position", l.global_position + Vector3(0, 1.2, 0), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)

func _physics_process(dt: float) -> void:
	invuln -= dt
	if O714.ON and C24._rattled.is_empty(): C24.clock += dt      # o714: (all tick() does then)
	else: C24.tick(dt)
	if O714.ON and bolts.is_empty() and shots.is_empty() and pickups.is_empty():
		if not brambles.is_empty(): _step_brambles(dt)
		return
	var space := get_world_3d().direct_space_state
	if not O714.ON or not bolts.is_empty(): _step_projectiles(dt, space)
	if not O714.ON or not brambles.is_empty(): _step_brambles(dt)
	# enemy shots
	var hero_c := player.global_position + Vector3(0, 0.9, 0) if player else Vector3.ZERO
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var from: Vector3 = s.node.global_position
		var to: Vector3 = from + s.vel * dt
		s.life -= dt
		var seg := to - from
		var k := clampf((hero_c - from).dot(seg) / maxf(seg.length_squared(), 1e-6), 0, 1)
		var miss_d := (from + seg * k).distance_to(hero_c) if player else INF
		var hit_hero := miss_d < 0.6
		var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 1
		var hw := space.intersect_ray(q)
		if s.get("reflected", false):
			# a batted-back shot: it flies at the bots instead
			var struck: Node = null
			for t in get_tree().get_nodes_in_group("targets"):
				if not t.dead and (t.center() as Vector3).distance_to(to) < (2.2 if t.is_in_group("boss") else 1.1): struck = t; break
			if struck or hw or s.life <= 0.0:
				if struck:
					src = "parry"; struck.damage(4.0 if struck.is_in_group("boss") else 3.0, to, s.vel.normalized()); src = ""
					damage_number(to, 4.0 if struck.is_in_group("boss") else 3.0, struck.dead)
					FX.sparks(to, Color(1, 0.9, 0.5), 18, 6); Snd.at("melee_hit", to, 0)
				else: FX.sparks(to, Color(1, 0.8, 0.4), 8, 4)
				s.node.queue_free(); shots.remove_at(i); continue
			s.node.global_position = to
			continue
		# a wrench swing in front of Vesk bats the shot back at the nearest bot (a parry)
		if player and player.melee_t > 0.14 and to.distance_to(hero_c) < 2.1 \
				and (to - hero_c).normalized().dot(Vector3(sin(player.face_yaw), 0, cos(player.face_yaw))) > -0.1:
			_parry(s, to)
			continue
		# a dash through a shot is a close call: it flies past, time slows for a breath and the dash
		# is ready again, so a good read chains straight into the counter
		if miss_d < 1.4 and player.since_dash < 0.4:
			hit_hero = false
			if not s.get("dodged", false):
				s.dodged = true
				_close_call()
		if hit_hero or hw or s.life <= 0.0:
			if hit_hero: H495.launch = from - s.vel * (3.0 - s.life); hurt_player(1, from); H495.launch = Vector3.INF   # hurt495: the arrow points at who fired
			elif hw: preload("res://scripts/level/i656/i656_rec.gd").enemy_shot(hw.position, s.vel)   # i798: a crate or barrel it ends on tips
			FX.sparks(to, Color(1, 0.4, 0.25), 8, 4)
			s.node.queue_free(); shots.remove_at(i); continue
		s.node.global_position = to
		preload("res://scripts/level/i656/i656_rec.gd").enemy_flight(s, dt)   # i825: a case or cone it flies through moves
	# pickups
	if player and (not O714.ON or not pickups.is_empty()):
		var target := player.global_position + Vector3(0, 0.8, 0)
		if _q_drop == null or _q_for != player.get_instance_id(): _kept_queries()
		for i in range(pickups.size() - 1, -1, -1):
			var p: Dictionary = pickups[i]
			var was := []
			if O714.CHECK: was = O714.drop_was(space, p, p.node.global_position, p.node.scale, (p.node.basis as Basis).orthonormalized().get_euler(), target, magnet, _no_c324, player, dt)
			p.t += dt
			var pos: Vector3 = p.node.global_position
			var d := pos.distance_to(target)
			if p.t > float(p.get("pull", 0.5)) and (d < (10.0 if p.kind == "nut" else 3.5) * magnet or (p.kind == "nut" and p.t > 2.2)):
				var aim: Vector3 = p.get("wp", target) if not _no_c324 else target   # collect324: a hop point over a wall
				p.vel = p.vel.lerp((aim - pos).normalized() * maxf(14.0, 30.0 - d * 1.5), 1.0 - exp(-10.0 * dt))
			else:
				p.vel.y -= 20.0 * dt
			pos += p.vel * dt
			var q := _q_drop      # (o714: kept) collect324: not Vesk: a drop over his head bounced off him and never arrived
			if not O714.ON:
				q = PhysicsRayQueryParameters3D.new(); q.collision_mask = 1
				if not _no_c324 and player: q.exclude = [player.get_rid()]
			q.from = pos + Vector3(0, 0.3, 0); q.to = pos - Vector3(0, 0.12, 0)
			var g := space.intersect_ray(q)
			if g and p.vel.y < 0:
				if p.has("pull") and p.vel.y < -3.0: p.node.scale = Vector3(1.35, 0.6, 1.35)   # a squashy little bounce
				pos.y = g.position.y + 0.12; p.vel.y = absf(p.vel.y) * (0.55 if p.has("pull") else 0.4); p.vel.x *= 0.7; p.vel.z *= 0.7
			if not O714.ON or O714.belted(p, g): pos = preload("res://scripts/level/belt295/belt295.gd").ride(p, g, pos, dt)   # belt295: rides a running belt
			if p.has("pull"):
				var size: Vector3 = p.node.scale
				if not O714.ON or not size.is_equal_approx(Vector3.ONE): p.node.scale = size.lerp(Vector3.ONE, 1.0 - exp(-12.0 * dt))
			p.node.global_position = pos
			p.node.rotation += p.spin * dt
			if O714.CHECK: O714.note("drop", O714.drop_same(was, p), "%s %s, was %s" % [p.kind, [p.node.global_position, p.vel, p.node.scale, p.node.rotation], was])
			if d < 0.75:
				match p.kind:
					"nut":
						# a run of sprockets climbs in pitch, so scooping up a big pile sounds like it
						var now := Time.get_ticks_msec()
						nut_chain = nut_chain + 1 if now - nut_last < 450 else 0
						nut_last = now
						if no_nut_juice:
							Game.add_nuts(10); Snd.play("nut_pickup", -8, 0.03, 0.03, 1.0 + minf(nut_chain, 12) * 0.045)
						else:
							# the climb goes further, a chime marks every 8th, and each one winks gold at Vesk
							Game.add_nuts(10)
							if _no_c324 or now - _nut_snd_t >= 55:   # collect324: at most ~18 collect sounds a second on a big spray (the pitch still climbs)
								_nut_snd_t = now; nut_snd += 1
								Snd.play("nut_pickup", -8, 0.02, 0.02, 1.0 + minf(nut_chain, 20) * 0.04)
							if nut_chain > 0 and nut_chain % 8 == 0: Snd.play("combo_up" if Snd.has_sound("combo_up") else "nut_pickup", -12, 0.0, 0.0, 1.0 + minf(nut_chain, 32) * 0.02)
							if nut_chain % 2 == 0: FX.sparks(target, Color(1, 0.85, 0.35), 3, 2.5)
					"ammo": _collect_ammo(); Snd.play("cell_pickup", -5, 0.1); Snd.play("weapon_switch", -10)
					_: heal(1); Snd.play("cell_pickup", -3)
				p.node.queue_free(); pickups.remove_at(i); continue
			if p.t > 25.0 or pos.y < -40.0:
				if p.kind == "nut" and not _no_wallet313 and target.y > -30.0:
					# wallet313: a sprocket that sprayed off an edge and fell out of the world is not lost (the wallet and the save
					# had counted it): it comes back to Vesk from above and is scooped up as normal
					p.node.global_position = target + Vector3(0, 3.0, 0); p.vel = Vector3.ZERO; p.t = 5.0; p.erase("pull")
					continue
				p.node.queue_free(); pickups.remove_at(i)

## o714: the ray queries of the tick, kept (they are the same but for their ends)
var _q_drop: PhysicsRayQueryParameters3D       # a drop's floor
var _q_bolt: PhysicsRayQueryParameters3D       # a bolt's way
var _q_for := 0                                # Vesk's instance id they leave out
func _kept_queries() -> void:
	_q_for = player.get_instance_id() if player else 0
	_q_drop = PhysicsRayQueryParameters3D.new(); _q_drop.collision_mask = 1
	_q_bolt = PhysicsRayQueryParameters3D.new(); _q_bolt.collision_mask = 1 | 4
	if player:
		_q_bolt.exclude = [player.get_rid()]
		if not _no_c324: _q_drop.exclude = [player.get_rid()]

func _step_projectiles(dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var spawn_after: Array = []
	if _q_bolt == null or _q_for != (player.get_instance_id() if player else 0): _kept_queries()
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		if not is_instance_valid(b.node): bolts.remove_at(i); continue
		b.life -= dt
		var from: Vector3 = b.node.global_position
		if O714.ON and b.life > 0.0 and b.kind != "bomb" and b.kind != "seeker" and not b.has("exclude"):      # o714: free flight
			var fly: Vector3 = from + b.vel * dt
			_q_bolt.from = from; _q_bolt.to = fly
			var clear := space.intersect_ray(_q_bolt).is_empty()
			if O714.CHECK: O714.note("bolt", clear == O714.bolt_was(space, b, from, fly, player).is_empty(), "%s at %s" % [b.kind, from])
			if clear: b.node.global_position = fly; continue
		match b.kind:
			"bomb":
				b.vel.y -= 22.0 * dt
				b.node.rotation += b.spin * dt
				if b.has("stuck"):   # Sticky Shell: rides the bot until it goes off
					var sb = b.stuck
					if is_instance_valid(sb) and not sb.dead: b.node.global_position = sb.center()
					if b.life <= 0.0:
						src = "bomb"; _bomb_burst(b, b.node.global_position, spawn_after); src = ""
						b.node.queue_free(); bolts.remove_at(i)
					continue
				if b.get("home", false): _home_bomb(b, from, dt)
			"seeker":
				b.t += dt
				var tg = b.target
				if b.life < 0.3 and b.t < 12.0 and level("seeker_hive") >= 5 and Tune.on("hive_endless") and _seek_target(from, b.vel.normalized(), 20.0, []) != null:
					b.life += 1.2   # Endless Brood finisher: no burning out while bots are near
				if tg != null and (not is_instance_valid(tg) or tg.dead):
					tg = _seek_target(from, b.vel.normalized(), 30.0, []) if b.retarget > 0 else null
					if tg: b.retarget -= 1
					b.target = tg
				if tg == null and b.t > 0.25:
					tg = _seek_target(from, b.vel.normalized(), 30.0, []); b.target = tg
				var spd := minf(34.0, 16.0 + b.t * 30.0)
				var want: Vector3 = b.vel.normalized()
				if tg and b.t > 0.12:
					want = ((tg.center() as Vector3) - from).normalized()
				var wob := Vector3(sin(b.t * 13.0 + b.wob), cos(b.t * 11.0 + b.wob), 0) * 0.12
				# homing tightens as the drone flies, so it closes in instead of circling a bot it overshot
				var turn := ((11.0 if b.get("locked", false) else 7.0) + 10.0 * clampf(b.t - 0.3, 0.0, 0.6)) if b.t > 0.12 else 1.0
				b.vel = b.vel.normalized().slerp((want + wob).normalized(), 1.0 - exp(-turn * dt)) * spd * (1.15 if b.get("locked", false) else 1.0)
				if b.vel.length() > 0.1: b.node.global_basis = Basis(Quaternion(Vector3.UP, b.vel.normalized())) * Basis.from_scale(b.node.scale)
				if feel == null and b.node.get_child_count() > 0 and randf() < 0.4: FX.sparks(from, weapon_color("seeker_hive"), 1, 1.0)
		var to: Vector3 = from + b.vel * dt
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 1 | 4
		var ex: Array = b.get("exclude", [])
		if player: ex = ex + [player.get_rid()]
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if b.kind == "seeker" and (not hit or _target_of(hit.collider) == null) and b.target and is_instance_valid(b.target) and not b.target.dead:
			# proximity fuse so drones never orbit a target (checked along the whole step, so a drone diving
			# onto a bot doesn't hit the floor at its feet first)
			var tc: Vector3 = b.target.center()
			var seg := to - from
			var k := clampf((tc - from).dot(seg) / maxf(seg.length_squared(), 1e-6), 0.0, 1.0)
			var close := from + seg * k
			if close.distance_to(tc) < 0.8 and (not hit or from.distance_to(close) <= from.distance_to(hit.position) + 0.6):
				hit = { position = close, collider = b.target, normal = -b.vel.normalized() }
		if hit:
			var t := _target_of(hit.collider)
			match b.kind:
				"bomb":
					if t == null and b.bounces > 0 and b.life > 0.25:
						b.bounces -= 1
						var nrm: Vector3 = hit.normal
						b.vel = b.vel.bounce(nrm) * 0.45
						b.node.global_position = hit.position + nrm * 0.22
						Snd.at("lobber_bounce", hit.position, -4, 0.15, 0.05)
						if b.get("pin", false) or (not b.small and Tune.on("lobber_super")):   # Super Ball / Pinball Party
							_explode(hit.position, 1.8, 1.5, "thump_lobber", 0.45)
						continue
					if t != null and not b.small and Tune.on("lobber_sticky") and not b.has("stuck"):
						b.stuck = t; b.life = 0.6; b.dmg = float(b.dmg) * 1.3; b.vel = Vector3.ZERO
						Snd.at("lobber_bounce", hit.position, -2, 0.1, 0.0)
						float_text(hit.position + Vector3(0, 0.7, 0), "STUCK!", weapon_color("thump_lobber").lightened(0.3), 30)
						continue
					if feel and t == null: feel.impact(hit.position, hit.normal, hit.collider, b.wpn, b.kind, b.lv)
					src = "bomb"; _bomb_burst(b, hit.position + (hit.normal as Vector3) * 0.2, spawn_after); src = ""
					b.node.queue_free(); bolts.remove_at(i); continue
				"seed":
					_seed_burst(b, hit.position, t)
					b.node.queue_free(); bolts.remove_at(i); continue
				_:
					if t == null and b.kind == "pellet" and b.has("shot"): _bramble_at(hit.position, hit.normal, int(b.shot))
					if t == null and int(b.get("bounce", 0)) > 0:   # Bounce Bolts: ricochet once off scenery
						b.bounce = int(b.bounce) - 1
						var bn: Vector3 = hit.normal
						b.vel = b.vel.bounce(bn)
						b.node.global_position = hit.position + bn * 0.08
						b.node.global_basis = Basis(Quaternion(Vector3.UP, b.vel.normalized())) * Basis.from_scale(b.node.scale)
						FX.sparks(hit.position, weapon_color(b.wpn), 4, 3)
						continue
					if t and not t.dead:
						src = "hive_lock" if b.get("locked", false) else b.kind
						var hd := W25.hit_damage(b, t, hit.position)
						if b.get("lens", false) and hit.position.distance_to(b.lo) > 15.0: hd = snappedf(hd * 1.25, 0.1)   # Focus Lens
						var kill := _hit(t, hd, hit.position, b.vel.normalized(), b.wpn)
						src = "arc"
						if b.get("chain", false): _chain_arc(t, hit.position, b.dmg * 0.7)
						src = ""
						if not kill and b.has("shot"): _pollen(t, int(b.shot))
						if not kill and b.wpn == "seeker_hive": _queen_mark(t, hit.position)
						var endless := level("seeker_hive") >= 5 and Tune.on("hive_endless") and _drones_alive() < 12
						if kill and b.wpn == "seeker_hive" and (not b.get("child", false) or endless) and Tune.on("hive_rehatch"): _rehatch(hit.position, b)
						if feel: feel.hit_bot(hit.position, b.vel.normalized(), b.wpn, b.kind, kill)
						if b.get("pierce", 0) > 0 and (not kill or b.kind == "lance"):
							b.pierce -= 1
							var rid_ex: Array = b.get("exclude", [])
							rid_ex.append(hit.rid); b.exclude = rid_ex
							b.node.global_position = hit.position + b.vel.normalized() * 0.05
							FX.sparks(hit.position, GOLD if b.kind != "lance" else Color(0.7, 1, 1), 6, 4)
							continue
						Snd.at("bolt_hit", hit.position, -6, 0.12, 0.04)
					elif feel: feel.impact(hit.position, hit.normal, hit.collider, b.wpn, b.kind, level(b.wpn))
					FX.sparks(hit.position, weapon_color(b.wpn), preload("res://scripts/level/hitsurf381/hitsurf381.gd").spark_n(8 if b.kind != "pellet" else 3, hit.position), 4)   # hitsurf381: not a spray on soft things
					b.node.queue_free(); bolts.remove_at(i); continue
		b.node.global_position = to
		if b.life <= 0.0:
			if b.kind == "bomb": src = "bomb"; _bomb_burst(b, to, spawn_after); src = ""
			elif b.kind == "seed": _seed_burst(b, to, null)
			elif b.kind == "pellet" and b.has("shot"): _bramble_drop(to, int(b.shot))
			elif b.kind == "pellet" and b.wpn == "scatter_bloom" and level("scatter_bloom") >= 5: FX.sparks(to, GOLD, 2, 2)
			b.node.queue_free(); bolts.remove_at(i)
	for s in spawn_after: _spawn_bomb(s[0], s[1], s[2], true)

## Homing Fuse: a falling bomb drifts sideways toward the nearest bot within 8 m.
func _home_bomb(b: Dictionary, from: Vector3, dt: float) -> void:
	var tk = b.get("trk")
	if tk != null and is_instance_valid(tk) and not tk.dead:   # Tracker Pops: chases its own bot
		var tv: Vector3 = (tk.center() as Vector3) - from
		var hs := maxf(Vector2(b.vel.x, b.vel.z).length(), 7.0)
		var nh := Vector2(b.vel.x, b.vel.z).lerp(Vector2(tv.x, tv.z).normalized() * hs, 1.0 - exp(-6.0 * dt))
		b.vel.x = nh.x; b.vel.z = nh.y
		return
	if b.vel.y > 2.0: return
	var best: Node3D = null
	var bd := 8.0
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var d := Vector2((t.center() as Vector3).x - from.x, (t.center() as Vector3).z - from.z).length()
		if d < bd: bd = d; best = t
	if best == null: return
	var to: Vector3 = best.center() - from
	var h := Vector2(to.x, to.z)
	var spd := maxf(Vector2(b.vel.x, b.vel.z).length(), 6.0)
	var nv := Vector2(b.vel.x, b.vel.z).lerp(h.normalized() * spd, 1.0 - exp(-3.5 * dt))
	b.vel.x = nv.x; b.vel.z = nv.y

## Re-Hatch (signature mod): a drone kill releases a fresh drone (which can't re-hatch again).
func _rehatch(at: Vector3, parent: Dictionary) -> void:
	var lv := level("seeker_hive")
	var d := (Vector3.UP + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))).normalized()
	var mi := _spawn(drone_mesh, gold_mat if lv >= 5 else drone_mat, at + Vector3(0, 0.5, 0), d)
	_light(mi, weapon_color("seeker_hive"), 0.9, 2.5)
	bolts.append({ node = mi, vel = d * 12.0, life = 3.0, dmg = parent.dmg, wpn = "seeker_hive", kind = "seeker",
		target = _seek_target(at, d, 30.0, []), t = 0.0, retarget = 1, wob = randf() * TAU, child = true, o = at })
	if feel: feel.trail(mi, "seeker", lv)
	FX.sparks(at, GOLD, 8, 3.0)

func _bomb_burst(b: Dictionary, pos: Vector3, spawn_after: Array) -> void:
	if not b.small and b.lv >= 5 and Tune.on("lobber_mega"):   # Mega Thump finisher: one huge blast and a shockwave
		_explode(pos, b.radius * 1.8, b.dmg * 2.0, "thump_lobber", 1.6)
		FX.ring(pos, GOLD, 2.6); FX.ring(pos, weapon_color("thump_lobber"), 1.8)
		_knock_all(pos, b.radius * 1.8, 5.0)
		float_text(pos + Vector3(0, 1.2, 0), "MEGA THUMP!", GOLD, 46)
		return
	_explode(pos, b.radius, b.dmg, "thump_lobber", 0.6 if b.small else 1.0)
	if not b.small and b.lv >= 5:
		for k in 3:
			var a := k * TAU / 3.0 + randf() * 0.5
			spawn_after.append([pos + Vector3(0, 0.4, 0), Vector3(cos(a) * 6.0, 8.0, sin(a) * 6.0), b.lv])

func _chain_arc(from_t: Node, point: Vector3, dmg: float) -> void:
	if Tune.on("lancer_thunder") and level("arc_lancer") >= 5: _thunderhead(from_t, point, dmg); return
	var best: Node3D = null
	var bd := 7.0
	for t in get_tree().get_nodes_in_group("targets"):
		if t == from_t or t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var d := (t.center() as Vector3).distance_to(point)
		if d < bd: bd = d; best = t
	if best:
		_arc_line(point, best.center())
		_hit(best, snappedf(dmg, 0.1), best.center(), (best.center() - point).normalized(), "arc_lancer")
		FX.sparks(best.center(), GOLD, 6, 4)


# ---------------------------------------------------------------- upgrade tree effects (systems/tuneup.gd)
## Sky Rail (Arc Lancer finisher): the vent leaves as one rail of lightning through every bot in a line, up to the
## first wall. Hotter = harder.
func _sky_rail(muzzle: Vector3, dir: Vector3, h: float, lv: int) -> bool:
	var end := muzzle + dir * 60.0
	var q := PhysicsRayQueryParameters3D.create(muzzle, end, 1)
	if player: q.exclude = [player.get_rid()]
	var w := get_world_3d().direct_space_state.intersect_ray(q)
	if w: end = w.position
	var seg := end - muzzle
	var dmg := snappedf(3.0 + 7.0 * h + 0.3 * (lv - 1), 0.1)
	var n := 0
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var c: Vector3 = t.center()
		var k := clampf((c - muzzle).dot(seg) / maxf(seg.length_squared(), 1e-6), 0.0, 1.0)
		if c.distance_to(muzzle + seg * k) > (2.2 if t.is_in_group("boss") else 1.0): continue
		src = "lance"; _hit(t, dmg, c, dir, "arc_lancer"); src = ""
		FX.sparks(c, GOLD, 10, 5.0)
		n += 1
	var mi := MeshInstance3D.new(); mi.mesh = bolt_mesh; mi.material_override = lance_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = muzzle + seg * 0.5
	mi.global_basis = beam_basis(muzzle, end, 2.2)   # lance465
	var tw := mi.create_tween()
	tw.tween_method(func(f: float): if is_instance_valid(mi): mi.global_basis = beam_basis(muzzle, end, 2.2 * f), 1.0, 0.05, 0.28)
	tw.tween_callback(mi.queue_free)
	_light(mi, Color(0.8, 1.0, 1.0), 6.0, 6.0)
	vents += 1; rails += 1
	fire_kick = 2.6
	FX.shake(0.5 + 0.3 * h); FX.ring(muzzle, GOLD, 0.6)
	Snd.play("blaster", 0, 0.0, 0.0, 0.5)
	if n >= 2: float_text(end.lerp(muzzle, 0.5) + Vector3(0, 0.8, 0), "SKY RAIL x%d!" % n, GOLD, 40)
	Game.combat_event.emit("lance_vent", muzzle)
	return true

## Meltdown (Arc Lancer finisher): full heat bursts in a lightning nova round the hero instead of jamming.
func _meltdown(at: Vector3) -> void:
	heat = 0.0; overheated = false; cool = maxf(cool, 0.25)
	var c: Vector3 = player.global_position + Vector3(0, 1.0, 0) if player else at
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var tc: Vector3 = t.center()
		if tc.distance_to(c) > 6.0: continue
		_arc_line(c, tc)
		_hit(t, 3.0, tc, (tc - c).normalized(), "arc_lancer")
	_knock_all(c, 6.0, 6.0)
	novas += 1
	FX.ring(c - Vector3(0, 0.9, 0), GOLD, 1.8); FX.ring(c - Vector3(0, 0.9, 0), Color(0.6, 1.0, 1.0), 1.2)
	FX.sparks(c, GOLD, 30, 9.0); FX.shake(0.6)
	Snd.play("explode_small", -1, 0.05, 0.0); Snd.play("overheat", -6, 0.0, 0.0, 1.4)
	float_text(c + Vector3(0, 1.4, 0), "MELTDOWN!", GOLD, 44)

## Thunderhead (Arc Lancer finisher): the arc hops on from bot to bot within 8 m, up to 5 hops, each 15% harder.
func _thunderhead(from_t: Node, point: Vector3, dmg: float) -> void:
	var hit_set: Array = [from_t]
	var p := point
	for hop in 5:
		var best: Node3D = null
		var bd := 8.0
		for t in get_tree().get_nodes_in_group("targets"):
			if t in hit_set or t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
			var d := (t.center() as Vector3).distance_to(p)
			if d < bd: bd = d; best = t
		if best == null: return
		dmg *= 1.15
		_arc_line(p, best.center())
		_hit(best, snappedf(dmg, 0.1), best.center(), (best.center() - p).normalized(), "arc_lancer")
		FX.sparks(best.center(), GOLD, 6, 4)
		hit_set.append(best); p = best.center()

## Shoves every bot (not bosses) within r away from `at`.
func _knock_all(at: Vector3, r: float, k: float) -> void:
	for t in get_tree().get_nodes_in_group("bots"):
		if t.dead or not t.has_method("knock"): continue
		var d: Vector3 = (t.center() as Vector3) - at
		if d.length() > r: continue
		var f := Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.1 else Vector3.FORWARD
		t.knock(f * k * (1.0 - 0.5 * d.length() / r) + Vector3(0, 2.0, 0))

## Sunflower Slug (Scatter Bloom finisher): one spinning seed.
func _fire_seed(muzzle: Vector3, dir: Vector3, lv: int) -> void:
	var mi := _spawn(pellet_mesh, gold_mat, muzzle, dir); mi.scale = Vector3.ONE * 3.0
	_light(mi, GOLD, 2.0, 3.0)
	bolts.append({ node = mi, vel = dir * 60.0, life = 1.2, dmg = 2.0 + 0.1 * lv, wpn = "scatter_bloom", kind = "seed", lv = lv })
	if feel: feel.trail(mi, "pellet", lv)
	FX.sparks(muzzle, weapon_color("scatter_bloom"), 10, 6.0)
	if feel == null: Snd.play("scatter_fire", -4, 0.06, 0.0)
	FX.shake(0.25)
	fire_kick = 1.6

func _seed_burst(b: Dictionary, at: Vector3, t: Node) -> void:
	var dir: Vector3 = b.vel.normalized()
	var ex: Array = []
	if t and not t.dead:
		_hit(t, b.dmg, at, dir, "scatter_bloom")
		if t is CollisionObject3D: ex.append((t as CollisionObject3D).get_rid())
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD)
	var lv := int(b.get("lv", 5))
	for k in 14:
		var a := k * TAU / 14.0
		var r := 0.35 if k % 2 == 0 else 0.7
		var d := (basis * Vector3(cos(a) * r, sin(a) * r, -1.0)).normalized()
		var mi := _spawn(pellet_mesh, gold_mat, at - dir * 0.3, d)
		bolts.append({ node = mi, vel = d * 42.0, life = 0.32, dmg = 0.6 + 0.08 * (lv - 1), wpn = "scatter_bloom", kind = "pellet",
			pierce = 1, exclude = ex })
	FX.ring(at, GOLD, 0.7); FX.sparks(at, weapon_color("scatter_bloom"), 16, 6.0)
	Snd.at("scatter_punch", at, -3, 0.05, 0.0)

## Pollen Puff: three petals from one shot on one bot make it sneeze and stall.
func _pollen(t: Node, shot: int) -> void:
	if not Tune.on("bloom_pollen") or t.is_in_group("boss") or t.get("stun") == null: return
	var key := "%d:%d" % [shot, t.get_instance_id()]
	var n := int(_pollen_n.get(key, 0)) + 1
	_pollen_n[key] = n
	if _pollen_n.size() > 300: _pollen_n.clear()
	if n == 3:
		t.stun = maxf(float(t.stun), 0.9)
		FX.sparks(t.center(), Color(1.0, 0.95, 0.5), 12, 3.0)
		float_text((t.center() as Vector3) + Vector3(0, 0.9, 0), "ACHOO!", Color(1.0, 0.9, 0.5), 30)

## Bramble Patch (Scatter Bloom finisher): petals that miss take root on the floor.
func _bramble_on() -> bool:
	return level("scatter_bloom") >= 5 and Tune.on("bloom_bramble")

func _bramble_drop(at: Vector3, shot: int) -> void:
	if not _bramble_on(): return
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3(0, -4, 0), 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h: _bramble_at(h.position, h.normal, shot)

func _bramble_at(at: Vector3, nrm: Vector3, shot: int) -> void:
	if not _bramble_on() or nrm.y < 0.6: return
	if int(_bramble_shot.get(shot, 0)) >= 3: return
	for p in brambles:
		if (p.pos as Vector3).distance_to(at) < 1.4: return
	if _bramble_shot.size() > 50: _bramble_shot.clear()
	_bramble_shot[shot] = int(_bramble_shot.get(shot, 0)) + 1
	if brambles.size() >= 10:
		var old: Dictionary = brambles.pop_front()
		if is_instance_valid(old.node): old.node.queue_free()
	var root := Node3D.new(); add_child(root); root.global_position = at
	for k in 5:
		var mi := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.12, 0.45, 0.12); mi.mesh = pm
		mi.material_override = gold_mat if k % 2 == 0 else pellet_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var a := k * TAU / 5.0 + randf() * 0.5
		mi.position = Vector3(cos(a) * 0.35, 0.2, sin(a) * 0.35)
		mi.rotation = Vector3(randf_range(-0.4, 0.4), a, randf_range(-0.4, 0.4))
	root.scale = Vector3.ONE * 0.05
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.15)
	brambles.append({ node = root, pos = at, t = 3.0, tick = 0.0 })

func _step_brambles(dt: float) -> void:
	for i in range(brambles.size() - 1, -1, -1):
		var p: Dictionary = brambles[i]
		p.t -= dt; p.tick -= dt
		if p.t <= 0.0 or not is_instance_valid(p.node):
			if is_instance_valid(p.node):
				var nd: Node3D = p.node
				var tw := nd.create_tween(); tw.tween_property(nd, "scale", Vector3.ONE * 0.05, 0.2); tw.tween_callback(nd.queue_free)
			brambles.remove_at(i); continue
		if p.tick > 0.0: continue
		p.tick = 0.4
		for t in get_tree().get_nodes_in_group("bots"):
			if t.dead: continue
			var c: Vector3 = t.center()
			if Vector2(c.x - p.pos.x, c.z - p.pos.z).length() > 1.3 or absf(c.y - p.pos.y) > 2.2: continue
			_hit(t, 0.3, c, Vector3.UP, "scatter_bloom")
			if t.get("stun") != null: t.stun = maxf(float(t.stun), 0.35)

## Tracker Pops: a bomblet's own bot (the nearest within 14 m it hasn't just given to another bomblet).
func _tracker_pick(at: Vector3) -> Node3D:
	_trk_recent = _trk_recent.filter(func(x): return is_instance_valid(x))
	var best: Node3D = null
	var bs := INF
	for t in get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate") or t.is_in_group("switches"): continue
		var d := (t.center() as Vector3).distance_to(at)
		if d > 14.0: continue
		var sc := d + (20.0 if t in _trk_recent else 0.0)
		if sc < bs: bs = sc; best = t
	if best:
		_trk_recent.append(best)
		if _trk_recent.size() > 3: _trk_recent.pop_front()
	return best

func _drones_alive() -> int:
	var n := 0
	for b in bolts: if b.kind == "seeker": n += 1
	return n

## Queen's Mark (Seeker Hive finisher): five drone hits on one bot pop it for one huge hit.
func _queen_mark(t: Node, at: Vector3) -> void:
	if not Tune.on("hive_mark") or level("seeker_hive") < 5 or t.dead: return
	var m := int(t.get_meta("qmark", 0)) + 1
	if m < 5:
		t.set_meta("qmark", m)
		FX.sparks(at, GOLD, 2 + m, 2.0)
		return
	t.set_meta("qmark", 0)
	mark_pops += 1
	FX.ring(t.center(), GOLD, 0.9); FX.sparks(t.center(), GOLD, 24, 6.0); FX.shake(0.3)
	Snd.at("explode_small", at, -2, 0.05, 0.0)
	float_text((t.center() as Vector3) + Vector3(0, 1.1, 0), "QUEEN'S MARK!", GOLD, 38)
	_hit(t, 8.0, t.center(), Vector3.UP, "seeker_hive")
