extends RefCounted
## vesksnd401 (H201, 2026-12-14): Vesk's own sounds sit right in the mix. `--no-vesksnd401` = off.
## See /mnt/project-files/manager/vesksnd401/report.md. Logger: `--vesksnd401-log[=out.tsv]` (vesksnd401_log.gd).
## Hooks: Snd._play2 / Snd._play3 call heard() for the logger.
static var ON := not OS.get_cmdline_user_args().has("--no-vesksnd401")
static var LOG := Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--vesksnd401-log"))
static var inst: Node = null
static var pan_node: Node = null          # vesksnd401_pan.gd (PC): the "Vesk401" bus and its panner

## Vesk's own sound keys (Snd.play key, before the pick group). 3D sounds within NEAR of Vesk count too (logger).
const KEYS := ["land", "land_heavy", "jump", "double_jump", "dash", "dash_whoosh", "grind_start", "hook_fire", "hook_latch",
	"melee_swing", "melee_hit", "slam_impact", "hurt", "hurt_armor", "blaster", "scatter_fire", "scatter_punch", "scatter_rack",
	"lobber_fire", "seeker_fire", "overheat", "ammo_empty", "weapon_switch", "bounce_pad", "a35_swing_cancel", "a35_quench",
	"a35_quick_draw", "lance_ready", "blaster_tail"]
const PREFIX := ["s497_", "step_", "move_", "slide_", "wrench_"]
static func is_vesk(key: String) -> bool:
	if KEYS.has(key): return true
	for p in PREFIX: if key.begins_with(p): return true
	return false

## Beta 54: blaster_tail (a layer under every blaster shot) is a single file, so the same file played on 233 of 234
## shots. It only moved with the shot's own pitch, always in step with it. Layers with one file now get their own
## small variation on top: pitch x0.96-1.04, -1.2..+0.4 dB, 0-18 ms later. Returns [db add, pitch mult, extra delay s].
const JITTER_LAYERS := ["blaster_tail"]
static func layer_jitter(ln: String) -> Array:
	if not ON or not JITTER_LAYERS.has(ln): return [0.0, 1.0, 0.0]
	return [randf_range(-1.2, 0.4), randf_range(0.96, 1.04), randf_range(0.0, 0.018)]

static func heard(p: Node, key: String, c: String) -> void:
	if inst != null and is_instance_valid(inst): inst.heard(p, key, c)

## where Vesk's chest sits across the screen, -1 (left edge) .. 1 (right edge), for a screen of this aspect
static func screen_x(cam: Camera3D, pl: Node3D, aspect: float) -> float:
	var l: Vector3 = cam.global_transform.affine_inverse() * (pl.global_position + Vector3(0, 1.0, 0))
	if l.z > -0.05: return 0.0
	var half_w := tan(deg_to_rad(cam.fov) * 0.5) * (aspect if cam.keep_aspect == Camera3D.KEEP_HEIGHT else 1.0)
	return clampf((l.x / -l.z) / maxf(half_w, 0.01), -1.0, 1.0)

# ------------------------------------------------------------------ levels (made by tools/vesksnd401_trims.py from mix233 rms.json)
## file -> dB: each file of one of Vesk's pick groups brought to its group's median active RMS (after Snd.FILE_TRIM).
## Steps inside a floor set were up to 6 dB apart, wrench hits and slam impacts 7-10 dB, one jump take 3.5 dB hot.
const FILE := {"blaster_3": 1.2, "jump_1": -3.5, "melee_hit": 4.8, "melee_hit_1": -4.9, "slam_impact_1": 2.9, "slam_impact_2": -2.8,
	"step_concrete_2": 2.0, "step_concrete_3": -3.6, "step_concrete_4": -1.2, "step_concrete_6": -2.7, "step_grass_1": 0.8,
	"step_gravel_1": -0.8, "step_gravel_2": 1.2, "step_gravel_3": 1.8, "step_gravel_4": 0.8, "step_gravel_5": -1.1, "step_gravel_6": -0.9,
	"step_gravel_7": -0.8, "step_gravel_8": 1.6, "step_metal": -1.6, "step_metal_1": 2.3, "step_metal_3": -1.5, "step_metal_4": 2.0,
	"step_metal_5": 0.9, "step_metal_6": -1.6, "step_metal_7": -1.4, "step_stone_2": -2.2, "step_stone_4": 1.2, "step_stone_7": 1.2,
	"step_stone_8": -1.8, "step_tile_5": -1.1, "step_wood_3": 1.4}
## floor set -> dB on top of Snd.STEP_TRIM: the sets were ~10 dB apart (stone -11.7, concrete -20.6, tile -21.4 active RMS); now
## within 3.5 dB, hard to soft: metal -14.5, stone / wood -15.5, gravel -16.5, concrete / tile -17, grass -18.
const SURF := {"step_metal": -0.5, "step_stone": -3.8, "step_wood": -1.7, "step_gravel": 1.1, "step_concrete": 3.6, "step_tile": 4.4,
	"step_grass": 1.0}

## Snd.play: a floor set's step level
static func step_db(n: String) -> float:
	return float(SURF.get(n, 0.0)) if ON else 0.0

## Snd._play2: a file's level inside its group (Vesk's keys only)
static func file_db(key: String, c: String) -> float:
	if not ON or not FILE.has(c) or not is_vesk(key): return 0.0
	return float(FILE[c])

## Snd._play2: Vesk's own 2D sounds go through the "Vesk401" bus, panned toward where he stands on screen (PC)
static func bus(key: String, b: StringName) -> StringName:
	if not ON or pan_node == null or not is_instance_valid(pan_node) or not is_vesk(key): return b
	if b != &"SFX" and b != &"Near386": return b
	return pan_node.route(b)

## player._swing_cancel: the swing was cut short (a dash), so its whoosh is pulled out fast instead of ringing on
static func swing_cancel() -> void:
	if not ON: return
	for p in Snd.pool:
		if p.playing and str(p.get_meta("n", "")) == "melee_swing" and p.get_playback_position() > 0.02:
			var tw: Tween = p.create_tween()
			tw.tween_property(p, "volume_db", p.volume_db - 30.0, 0.07)
			tw.tween_callback(p.stop)
			stats.cut += 1

static var stats := {"cut": 0}
