extends RefCounted
## sound497 (2026-12-22; `--no-sound497` = off, PC only): Vesk's footsteps and body sounds fit the floor and don't repeat.
##   files      land, land_heavy, dash, dash_whoosh, hook_fire, hook_latch, rope_swing, grind_start, double_jump
##              and jet_ignite each had one file, grass three steps: two or three more takes of each. Seven recordings that came in
##              22-90 ms late and the eight cobble steps (almost only sub-bass, so 8-12 dB quieter to the ear than other floors)
##              are re-cut (OWN, same names in the game).
##   dash       a dash on the ground scuffs the floor it starts on.
##   slide      starts with a scrape of the floor instead of a landing thud.
##   ledge      gloves on the lip and the lip's own surface instead of a landing thud with the floor far below.
##   glide      touching down out of a glide is a soft step (it was silent under 3 m/s).
##   vault      the wrench plants on what is vaulted, not on the floor beside it.
##   rail       running off the end or jumping off has the pipe spring back.
##   swing      letting go unclips the hook; the rope no longer sounds twice on the catch.
##   big drops  no rubble falling on lawns and boardwalks.
## Hooks: player.gd, audio_director.gd (landed, rope), snd.gd (_ready, _play2). Logger and drive: sound497_log.gd, sound497_drive.gd.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-sound497")
const S499 := preload("res://scripts/level/sound499/sound499.gd")
static func usable() -> bool: return ON and not Device.lite()

## every new take (dropped when off, snd.gd _ready)
const FILES := ["land_1", "land_2", "land_3", "land_heavy_1", "land_heavy_2", "dash_1", "dash_2", "dash_whoosh_1", "dash_whoosh_2",
	"hook_fire_1", "hook_fire_2", "hook_latch_1", "hook_latch_2", "grind_start_1", "grind_start_2", "step_grass_4", "step_grass_5",
	"step_grass_6", "s497_grab_1", "s497_grab_2", "s497_grab_3", "s497_unhook_1", "s497_unhook_2", "s497_unhook_3", "s497_railoff_1",
	"s497_railoff_2", "double_jump_1", "double_jump_2", "jet_ignite_1", "jet_ignite_2", "rope_swing_1", "rope_swing_2"]
## played from s497_<name>.ogg instead of <name>.ogg
const OWN := ["step_stone_1", "step_stone_2", "step_stone_3", "step_stone_4", "step_stone_5", "step_stone_6", "step_stone_7",
	"step_stone_8", "step_gravel_3", "step_wood_2", "step_grass_1", "step_grass_2", "step_grass_3", "jump_1", "grind_start"]
## file -> dB, on top of vesksnd401's: each group's files at one level to the ear (made by tools/sound497_trims.py)
const TRIM := {
	"land_1": 2.6, "land_2": 2.7, "land_3": 4.2, "land_heavy_1": 0.9, "land_heavy_2": 7.0, "dash_1": 0.1, "dash_2": 3.8,
	"dash_whoosh_1": 2.9, "dash_whoosh_2": 7.0, "hook_fire_1": -0.3, "hook_fire_2": 3.5, "hook_latch_1": 3.7, "hook_latch_2": 3.1, "grind_start_1": 1.0,
	"grind_start_2": 4.7, "step_grass_4": 6.2, "step_grass_5": 5.7, "step_grass_6": 5.8, "double_jump_1": 2.3, "double_jump_2": 7.0, "jet_ignite_1": 3.8,
	"jet_ignite_2": 4.1, "rope_swing_1": 3.1, "rope_swing_2": 0.9, "s497_grab_1": -0.3, "s497_grab_2": 2.2, "s497_grab_3": -2.5, "grind_start": 1.8,
	"jump_1": 4.7, "s497_railoff_1": 0.0, "s497_railoff_2": -0.6, "step_grass_1": -0.2, "step_grass_2": 2.4, "step_grass_3": -0.7, "step_gravel_3": -1.6,
	"step_stone_1": 5.6, "step_stone_2": 7.0, "step_stone_3": 7.0, "step_stone_4": 4.9, "step_stone_5": 5.4, "step_stone_6": 7.0, "step_stone_7": 6.7,
	"step_stone_8": 7.0, "step_wood_2": 2.0, "s497_unhook_1": 4.3, "s497_unhook_2": 1.7, "s497_unhook_3": 3.0}

## snd.gd _ready, before the groups are built: the pass's files in, or out
static func files(streams: Dictionary, dir: String) -> void:
	for n in OWN:
		streams.erase("s497_" + n)
		if usable() and streams.has(n): streams[n] = dir + "s497_" + n + ".ogg"
	if not usable():
		for n in FILES: streams.erase(n)

static func file_db(c: String) -> float:
	return float(TRIM.get(c, 0.0)) + S499.file_db(c) if usable() else 0.0

## one step of a floor's set, whatever Vesk stands on (Snd.play("step_metal") always asks for his own floor)
static func _step(set: String, db: float, pitch: float, gap := 0.03) -> void:
	var k := "step_" + set
	if not Snd._ok(k, gap): return
	db += Snd.STEP_TRIM.get(k, 0.0) + Snd.V401.step_db(k) + randf_range(-1.0, 0.4)
	if Snd.F353.LOG: Snd.F353.hear(k, db, "body")   # (a scuff, not a footstep: foley353's test scores those by foot plants)
	Snd._play2(Snd.pick(k), db, pitch * randf_range(0.94, 1.06), k)

static func _floor() -> String: return Snd.director.surface() if Snd._dir() else "metal"

## the footstep set of whatever is at pos (a lip, a crate top): surf221 and step204 look under a stand-in put there
static var _probe: Area3D = null
static func surface(pos: Vector3) -> String:
	if not Snd._dir() or Game.level == null: return "metal"
	if _probe == null or not is_instance_valid(_probe):
		_probe = Area3D.new(); _probe.name = "Sound497Probe"; _probe.monitoring = false; _probe.monitorable = false
		_probe.collision_layer = 0; _probe.collision_mask = 0
		Game.level.add_child(_probe)
	_probe.global_position = pos
	var s: String = Snd.director.Surf221.surface_at(_probe)
	if s == "": s = Snd.director.Step204.surface_at(_probe)
	if s != "": return s
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.4, 0), pos - Vector3(0, 0.6, 0), 1)
	var hit := _probe.get_world_3d().direct_space_state.intersect_ray(q)
	var n: Node = hit.collider if not hit.is_empty() else null
	for i in 4:
		if n == null or n == Game.level: break
		for k in Snd.director.NAME_SURFACE:
			if String(n.name).to_lower().contains(k[0]): return k[1]
		n = n.get_parent()
	return "metal"

# ------------------------------------------------------------------ hooks in player.gd
static func dash(p: Node) -> void:
	if usable() and p.grounded: _step(_floor(), -7.0, 0.88)

## true = handled (else the old landing thud)
static func slide() -> bool:
	if not usable(): return false
	_step(_floor(), -5.0, 0.76)
	return true

static func touch() -> void:
	if usable(): _step(_floor(), -10.0, 0.95)

static func ledge(lip: Vector3) -> bool:
	if not usable(): return false
	Snd.play("s497_grab", -7.0, 0.06)
	_step(surface(lip), -12.0, 0.95)
	return true

static func vault(at: Vector3) -> bool:
	if not usable(): return false
	_step(surface(at), -6.0, 1.0)
	return true

static func rail_off(jumped := false) -> void:
	if usable(): Snd.play("s497_railoff", -11.0 if jumped else -7.0, 0.06)

static func unhook() -> void:
	if usable(): Snd.play("s497_unhook", -7.0, 0.06)

# ------------------------------------------------------------------ hooks in audio_director.gd
## loose bits falling after a big landing: not on a lawn or a boardwalk
static func rubble(set: String) -> bool: return not usable() or not set in ["grass", "wood", "cloth"]
