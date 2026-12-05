extends Node
## Crew Chief kit (2026-11-29): the Relay Pylon mini-boss brought up to date with what Vesk has by then (weapon
## tricks, Dodger Ping, the Patch Drone) and with the pylon's own hazards (level/hazards/pylon_kinds.gd).
## enemy_chief.gd makes one as a child in _ready() and calls tick(), on_damage(), on_hazard(), crash().
## Every piece is a bonus: shooting the Chief still wins.
##   HOLD THE LINE  the Chief hauls up a striped site-hoarding panel in front of itself (it rises with a clank
##                  and a "HOLD THE LINE!" shout), then shoves forward behind it for a few seconds, popping single
##                  rivets over the top. Bolts into the front CLANG off (a sliver of damage). Get round its side
##                  or back (full damage, "FLANKED!"), vent a Vent Lance through it (PIERCED: the panel shatters,
##                  bonus damage and a stagger), batter it with heavy hits (wrench, slam, lobber: SMASHED), or
##                  Dodger Ping it (PINGED LOOSE). It can't bulldoze while it holds the panel.
##   MEDIC!         low on health (once) it whistles for a Patch Drone that tapes itself to the Chief and mends
##                  it from a small budget (the boss bar creeps back up) until it is swatted (three bolts, or a
##                  heavy hit on the Chief snaps the tape). Relaxed mends less, Spicy more. (foes41: on a level whose
##                  enemy roster leaves the Patch Drone out, level 1, it whistles for BACKUP! instead: the roster's
##                  stand-in, a Tin Hornet, joins the squad and nothing is mended. `--no-foes41`: the drone again.)
##   THE PYLON      the cable junction's arc FRIES the Chief, the counterweight FLATTENS it: both daze it (double
##                  damage) with a short immunity after, so they can't chain-lock it. A bulldoze into the junction
##                  trips it on the spot; one into the cable-drum cover smashes straight through (and dazes it).
## Health is shown only on the existing mini-boss bar (Game.boss_health); the Patch Drone has none.
## Flags: `--no-chief-kit` (none of this: the fight as before, and a bare pylon deck), finer: `--no-chief-shield`,
## `--no-chief-patch`, `--no-chief-hazards` (pylon pieces and the Chief's reactions to them); `--chief-kit-log`;
## `--chief-kit-force=shield|medic` (screenshots: the panel every time it can, the drone straight away).
## Meshes and materials are shared (hazards/look.gd caches them); nothing is built per frame or per shot.

const Look := preload("res://scripts/level/hazards/look.gd")
const Roster := preload("res://scripts/level/enemy_roster.gd")   # foes41
const PING_COL := Color(0.62, 1.0, 0.35)
const TEAL := Color(0.45, 1.0, 0.88)
const GOLD := Color(1, 0.8, 0.25)

const SHIELD_T := [4.5, 6.0, 7.0]      # seconds held up, by difficulty
const SHIELD_ARMOR := [4.0, 6.0, 8.0]  # heavy-hit damage it soaks before it's SMASHED
const SHIELD_FIRE := [2.2, 1.6, 1.4]   # a rivet over the top this often
const SHIELD_CD := 9.0                 # at least this long between panels
const RAISE_T := 0.55
const HEAL := [3.0, 5.0, 7.0]          # what its Patch Drone may mend
const PATCH_AT := 0.35                 # health fraction that brings the drone
const HAZ_DAZE := 1.8
const HAZ_IMMUNE := 4.5

static var _args := OS.get_cmdline_user_args()
static func off() -> bool:
	return _args.has("--no-chief-kit")
static func part_on(p: String) -> bool:
	return not off() and not _args.has("--no-chief-" + p)

var chief: Node3D              # enemy_chief.gd
var log_on := _args.has("--chief-kit-log")
var force := ""
var diff_i := 1
var t := 0.0
var stats := {}
# shield
var pivot: Node3D
var board: MeshInstance3D
var shield_state := "down"     # down, raise, up
var shield_k := 0.0
var armor := 0.0
var cracked := false
var shield_cd := 4.0           # not straight away
var fire_t := 0.0
var lance_t := 0.0
var glance_ms := 0
var flank_told := false
# ping
var ping_uses := -1
# patch
var patch_called := false
var backup_called := false    # foes41: the call brought the roster's stand-in, not a Patch Drone (no MEDIC! line)
var heal_left := 0.0
# hazards
var immune := 0.0

func _ready() -> void:
	diff_i = clampi(Game.difficulty, 0, 2)
	for a in _args: if a.begins_with("--chief-kit-force="): force = a.substr(18)
	if force == "shield": shield_cd = 1.5
	if part_on("shield"): _build_shield()
	Game.combat_event.connect(_on_event)

func _count(what: String) -> void:
	stats[what] = int(stats.get(what, 0)) + 1
	if log_on or Engine.has_meta("et_log"): print("[chief-kit] ", what)

func _on_event(kind: String, _at: Vector3) -> void:
	if kind == "lance_vent": lance_t = 0.5

# ------------------------------------------------------------------ per frame (from the chief)
func tick(dt: float) -> void:
	t += dt
	lance_t = maxf(0.0, lance_t - dt)
	immune = maxf(0.0, immune - dt)
	if shield_state == "down": shield_cd -= dt
	_tick_shield(dt)
	_tick_ping()
	_tick_patch()

# ------------------------------------------------------------------ HOLD THE LINE (the hoarding panel)
func _build_shield() -> void:
	var head: Node3D = chief.cap if chief.cap else chief.model
	pivot = Node3D.new(); pivot.name = "ChiefShield"; pivot.position = Vector3(0, -0.02, 0.66); head.add_child(pivot)
	board = Look.piece(pivot, Look.box(Vector3(1.25, 0.78, 0.06)), Look.mat("paint:#e2b12c"), Vector3(0, 0, 0))
	Look.piece(pivot, Look.box(Vector3(1.27, 0.13, 0.07)), Look.mat("hazard"), Vector3(0, 0.33, 0), false)
	Look.piece(pivot, Look.box(Vector3(1.27, 0.1, 0.07)), Look.mat("hazard"), Vector3(0, -0.34, 0), false)
	# a peep slot (it has to see where it's shoving) and two steel uprights it grips
	Look.piece(pivot, Look.box(Vector3(0.42, 0.07, 0.07)), Look.mat("metal:#20242a"), Vector3(0, 0.16, 0.002), false)
	for x in [-0.64, 0.64]:
		Look.piece(pivot, Look.box(Vector3(0.07, 0.9, 0.09)), Look.mat("metal:#4a4f58"), Vector3(x, -0.02, 0), false)
	# a red "keep out" bar across the middle
	Look.piece(pivot, Look.box(Vector3(0.9, 0.12, 0.065)), Look.mat("paint:#c8463c"), Vector3(0, -0.07, 0.0), false)
	pivot.visible = false

func can_shield() -> bool:
	return pivot != null and shield_state == "down" and shield_cd <= 0.0 and chief.hp > chief.max_hp * 0.12

func shield_time() -> float:
	return SHIELD_T[diff_i]

func raise() -> void:
	if pivot == null: return
	shield_state = "raise"; shield_k = 0.0; armor = SHIELD_ARMOR[diff_i]; cracked = false
	fire_t = 0.9
	board.material_override = Look.mat("paint:#e2b12c")
	pivot.visible = true
	var c: Vector3 = chief.center()
	if chief.combat: chief.combat.float_text(c + Vector3(0, 1.7, 0), "HOLD THE LINE!", GOLD, 60)
	Snd.at("crew_whistle", c, -2, 0.05, 0.1)
	Snd.at(Snd.alt("hz_cover_break", "melee_hit"), c, -8, 0.3, 0.05)
	Snd.at("boss_armor_clang", c, -6, 0.1, 0.1)
	FX.dust(chief.global_position + chief_fwd() * 1.1, 8, 1.0)
	Game.combat_event.emit("chief_shield", chief.global_position)
	_count("shield raised")
	if not Engine.has_meta("chief_shield_told") and Game.hud and Game.hud.has_method("toast_small"):
		Engine.set_meta("chief_shield_told", true)
		Game.hud.toast_small("PANEL UP! FLANK IT OR LANCE IT", GOLD)

func shield_up() -> bool:
	return shield_state == "raise" or shield_state == "up"

func lower(cd := SHIELD_CD) -> void:
	if not shield_up(): return
	shield_state = "down"; shield_cd = cd if force != "shield" else 2.0
	if pivot: pivot.visible = false

func _break(word: String, col: Color) -> void:
	if not shield_up(): return
	var at: Vector3 = pivot.global_position
	lower(SHIELD_CD + 2.0)
	FX.explosion(at, 0.55, [Look.mat("paint:#e2b12c"), Look.mat("hazard")])
	FX.sparks(at, col, 20, 7.0); FX.shake(0.6)
	Snd.at(Snd.alt("hz_cover_break", "crate_break"), at, 0, 0.08, 0.1)
	if chief.combat: chief.combat.float_text(at + Vector3(0, 1.0, 0), word, col, 56)
	Game.combat_event.emit("chief_shield_broke", chief.global_position)
	_count("shield broken: " + word)

func _tick_shield(dt: float) -> void:
	if pivot == null or not shield_up(): return
	if shield_state == "raise":
		shield_k = minf(1.0, shield_k + dt / RAISE_T)
		if shield_k >= 1.0: shield_state = "up"
	var k := shield_k
	pivot.scale = Vector3(1.0, maxf(0.05, k), 1.0)
	pivot.position.y = -0.02 - (1.0 - k) * 0.4
	if shield_state == "up" and chief.get("brain") == "shield":
		fire_t -= dt
		if fire_t <= 0.0:
			fire_t = SHIELD_FIRE[diff_i]
			chief.fire()

func chief_fwd() -> Vector3:
	var head: Node3D = chief.cap if chief.cap else chief.model
	var z: Vector3 = head.global_basis.z; z.y = 0
	return z.normalized() if z.length() > 0.01 else Vector3.FORWARD

## What a hit on the chief does while the panel is up. Returns the damage to apply.
func on_damage(amount: float, point: Vector3, dir: Vector3) -> float:
	if not shield_up(): return amount
	var fwd := chief_fwd()
	var d := dir; d.y = 0
	if d.length() < 0.05:
		d = chief.center() - point; d.y = 0
	var front := d.length() < 0.05 or d.normalized().dot(fwd) < -0.3
	var now := Time.get_ticks_msec()
	if not front:
		if not flank_told and chief.combat:
			flank_told = true
			chief.combat.float_text(point + Vector3(0, 0.6, 0), "FLANKED!", GOLD, 40)
		stats["flank hits"] = int(stats.get("flank hits", 0)) + 1
		return amount
	if lance_t > 0.0 and amount >= 2.0:
		lance_t = 0.0
		_break("PIERCED!", Color(0.85, 1.0, 1.0))
		chief.stagger(1.2)
		return amount * 1.5
	if amount >= 2.0:
		armor -= amount
		FX.sparks(point, Color(1, 0.85, 0.5), 14, 6.0)
		if armor <= 0.0:
			_break("SMASHED!", GOLD)
			return amount
		if not cracked and armor <= SHIELD_ARMOR[diff_i] * 0.5:
			cracked = true; board.material_override = Look.mat("rust:#9a7a2c")
		return amount * 0.5
	FX.hit_sparks(point, -d.normalized(), Color(0.95, 0.9, 0.7), 4)
	if now - glance_ms > 800:
		glance_ms = now
		if chief.combat: chief.combat.float_text(point + Vector3(0, 0.5, 0), "CLANG", Color(0.85, 0.85, 0.9), 30)
		Snd.at("boss_armor_clang", point, -9, 0.15, 0.08)
	chief.set("no_number_frame", Engine.get_physics_frames())
	stats["glances"] = int(stats.get("glances", 0)) + 1
	return amount * 0.15

# ------------------------------------------------------------------ Dodger Ping
func _tick_ping() -> void:
	var pn: Node = Game.main.get_node_or_null("DodgerPing") if Game.main else null
	if pn == null: return
	var u := int(pn.get("uses"))
	if ping_uses < 0: ping_uses = u
	if u == ping_uses: return
	ping_uses = u
	if chief.player == null or chief.player.global_position.distance_to(chief.global_position) > 26.0: return
	if shield_up(): _break("PINGED LOOSE!", PING_COL)

# ------------------------------------------------------------------ MEDIC! (a Patch Drone)
func _tick_patch() -> void:
	if patch_called or not part_on("patch") or chief.dead or Game.main == null: return
	if (chief.hp > chief.max_hp * PATCH_AT and not (force == "medic" and t > 2.5)) or _args.has("--no-patch"): return
	patch_called = true
	# foes41: a level whose roster leaves the Patch Drone out (level 1) whistles its stand-in in instead (a Tin
	# Hornet joins the squad, no repair, no MEDIC! call)
	var sub := Roster.pick("patch")
	if sub != "patch":
		if sub == "": return
		backup_called = true
		if chief.combat: chief.combat.float_text(chief.center() + Vector3(0, 1.7, 0), "BACKUP!", GOLD, 62)
		Snd.at("crew_whistle", chief.center(), 2, 0.05, 0.1)
		chief._call_in(sub, 1)
		_count("backup called instead of a patch drone (%s)" % sub)
		return
	heal_left = HEAL[diff_i]
	var pp: Vector3 = chief.player.global_position
	var away: Vector3 = chief.global_position - pp; away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	var p: Vector3 = chief.global_position + away * 4.0
	var z: Rect2 = chief.zone
	if z.size.x > 0.0:
		p.x = clampf(p.x, z.position.x + 1.0, z.end.x - 1.0); p.z = clampf(p.z, z.position.y + 1.0, z.end.y - 1.0)
	var d := ChiefPatch.new(); d.chief = chief; d.combat = chief.combat; d.player = chief.player; d.zone = z
	Game.main.add_child(d)
	d.global_position = Vector3(p.x, chief.global_position.y + 8.0, p.z)
	FX.ring(Vector3(p.x, chief.global_position.y + 0.05, p.z), TEAL)
	chief.squad.append(d)       # it panics and scatters with the rest when the Chief goes down
	var c: Vector3 = chief.center()
	if chief.combat: chief.combat.float_text(c + Vector3(0, 1.7, 0), "MEDIC!", TEAL, 62)
	Snd.at("crew_whistle", c, 2, 0.05, 0.1)
	Game.combat_event.emit("chief_medic", chief.global_position)
	_count("patch drone called (heal budget %.0f)" % heal_left)

## how much of a Patch Drone's repair the chief takes (the call-in's budget runs out)
func heal_take(n: float) -> float:
	var g := minf(n, heal_left)
	heal_left -= g
	if g > 0.0: stats["healed"] = float(stats.get("healed", 0.0)) + g
	return g

# ------------------------------------------------------------------ the pylon's hazards
## a hazard hurt the chief (systems/hazards.gd hurt_bot): fried by the junction, flattened by the weight
func on_hazard(word: String) -> void:
	if not part_on("hazards"): return
	_count("hazard hit: " + word)
	if immune > 0.0: return
	immune = HAZ_IMMUNE
	lower(SHIELD_CD * 0.5)
	chief.hazard_daze(HAZ_DAZE, word)

## the bulldoze hit something solid at `at`: a junction trips, cable-drum cover gets smashed through
func crash(at: Vector3) -> void:
	if not part_on("hazards"): return
	for h in get_tree().get_nodes_in_group("hazard"):
		var hp: Vector3 = (h as Node3D).global_position
		if Vector2(hp.x - at.x, hp.z - at.z).length() > 2.4 or absf(hp.y - at.y) > 2.0: continue
		if h.has_method("shock") and h.get("state") == "ready":
			h.shock(0.2); _count("bulldozed the junction")
		elif h.has_method("_seg_hits") and not h.get("dead"):     # kinds.gd Cover
			h.damage(99.0, (h as Node3D).global_position + Vector3(0, 0.6, 0), (hp - at).normalized())
			if chief.combat: chief.combat.float_text(hp + Vector3(0, 1.4, 0), "SMASHED THROUGH!", GOLD, 44)
			_count("bulldozed the cover")

# ------------------------------------------------------------------ autoplayer help (systems/zz_enemy_test.gd)
## a pylon hazard worth setting off now (the chief in its reach, Vesk clear of it), or null
static func ap_pick(tree: SceneTree, pp: Vector3) -> Node3D:
	var chiefs := tree.get_nodes_in_group("bots").filter(func(b): return not b.dead and b.get("kit") != null)
	if chiefs.is_empty(): return null
	var cp: Vector3 = (chiefs[0] as Node3D).global_position
	for h in tree.get_nodes_in_group("hazard"):
		var hp: Vector3 = (h as Node3D).global_position
		var dc := Vector2(cp.x - hp.x, cp.z - hp.z).length()
		var dv := Vector2(pp.x - hp.x, pp.z - hp.z).length()
		if h.has_method("shock") and h.get("state") == "ready" and dc < h.reach() - 0.4 and dv > h.reach() + 0.3: return h
		if h.get("over_chief") == true and dv > 2.6: return h
	return null

## is any chief holding its panel up? (the autoplayer vents a lance into it)
static func ap_shielded(tree: SceneTree) -> bool:
	for b in tree.get_nodes_in_group("bots"):
		var k = b.get("kit")
		if k != null and not b.dead and k.shield_up(): return true
	return false

## ------------------------------------------------------------------ the Chief's own Patch Drone
class ChiefPatch extends "res://scripts/enemy_patch.gd":
	var chief: Node3D
	func kind() -> String:
		return "patch"
	func _pick_ward() -> Node3D:
		if is_instance_valid(chief) and not chief.dead: return chief
		return super._pick_ward()
	func _ward_spot() -> Vector3:
		if ward != chief: return super._ward_spot()
		var wc: Vector3 = chief.center()
		var back: Vector3 = wc - player.global_position; back.y = 0
		back = back.normalized() if back.length() > 0.1 else Vector3.BACK
		return wc + back * 1.9 + Vector3(0, 1.9, 0)
	func _bubble_r(b: Node3D) -> float:
		return 1.6 if b == chief else super._bubble_r(b)
