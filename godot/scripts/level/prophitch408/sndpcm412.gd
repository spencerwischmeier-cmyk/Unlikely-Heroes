extends RefCounted
## sndpcm412 (2026-12-14, H212): prophitch408's decode-once swap widened from the props' sounds to the short one-shots
## the game plays most often. `--no-sndpcm412` = only prophitch408's prop sounds (as before); `--no-prophitch408` = none.
## Picked by count over a story-auto run (21 min) and three `--enemy-test=zone --et-bot` fights (yard_row, docks,
## plaza): every name below was played 10+ times, nearly all from Snd's pooled players at 0.6-1.0 ms a play (the Ogg
## decoder setup, see prophitch408.gd). Ranked by plays: the swap goes down this list until BUDGET is spent, so the
## rarest ones are the first to drop. Families: every variant Snd picks among (`blaster` = blaster, blaster_1..3).
## Footsteps (`step_*`, every surface) are added by prefix. Clips over prophitch408.MAX_LEN (3 s) are left as Ogg.
static var ON := not OS.get_cmdline_user_args().has("--no-sndpcm412")
## Never swapped: a PCM stream has no `loop` switch, and these are also held as loops by code that turns it on with
## `if "loop" in s: s.loop = true` on its own copy (machsnd357's lift and forklift). Swapping them would leave that
## loop playing once. (Every other name above was checked against Snd.loop / loop3, the ambient beds, machsnd357,
## windsnd365, snd148, crowd_audio and the area life scripts: none of them loops it.)
const LOOPED := ["lift_move", "s83_forklift_putt"]
const BUDGET := 20 * 1024 * 1024   # bytes of PCM for prophitch408 + this list together (measured: see report)

const FREQ := [
	# fights: shots, hits, kills, pickups (per minute of fighting these come first)
	"blaster_tail", "blaster", "blaster_snap", "nut_pickup", "impact_stone", "bolt_hit", "explode_sub", "explode_small",
	"hornet_buzz", "hornet_shot", "roller_roll", "chars_roller_hop", "chars_bot_break", "bot_die", "kill_tick",
	"melee_hit", "chars_roller_wake", "enemy_windup_hornet", "enemy_windup_slam", "enemy_windup_charge", "bot_spawn",
	"land", "dash", "dash_whoosh", "lance_ready", "combo_up", "hurt", "hurt_armor", "overheat", "roller_fuse",
	"cell_pickup", "chars_hornet_dive", "a35_roller_rev", "hr_sputter", "hr_popapart", "chars_crew_grumble",
	# the level around the walk: machines, hooks, crane, crowd, birds
	"s83_bot_servo", "panic_skycar_honk", "crane_move", "os_clank", "hook_lock",
	"hz_cargo_latch", "crane_warn", "crane_slam", "hook_latch", "hz_cargo_winch", "crane_spray", "s114_murmur",
	"s114_crew_clank", "a35_rattle", "mast_relay_click", "chars_dodger_happy", "os_hiss", "os_horn", "os_hammer",
	"a35_hint_card", "s83_confetti_pop", "s114_wing_flap", "gull_call", "checkpoint", "terrace_updraft", "job_popup",
	"rail_unlock", "hz_vent_hiss", "hz_vent_blast", "s114_pigeon_coo", "area_whoosh", "os_bird1", "os_bird2",
	"zone_alarm"]
