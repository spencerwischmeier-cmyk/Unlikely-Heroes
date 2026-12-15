extends RefCounted
## a11y440: the accessibility, display and audio settings still cover everything added since a11y217 (2026-12-10).
## `--no-a11y440` turns every change off. Probe: `--a11y440-probe` (a11y440_probe.gd), an on/off table, then quits.
## Each gap goes through a setting the game already has; there are no new options:
##   FLASHING LIGHTS REDUCED (Game.calm())
##     death407   the Crane Bot's dying eye sputter switched 0 <-> 8 at 22 rad/s (3.5 Hz) for 3 s. Game.glow's limiter
##                cut its height but it still flickered at 3.5 Hz. Reduced, it pulses at EYE_W rad/s (a11y217's stun pulse rate).
##     death407   a dying bot's eyes flicked up to 0.7 x their glow in 0.05 s and out again. Reduced, they only dim.
##     env402     the press lamps by the Turbines' press double-blinked 0.6 <-> 4.0 hard (two on/off steps every
##                1.6 s). Reduced, the same pattern goes through Game.glow: a soft swell.
##   SCREEN SHAKE (Game.shake_scale)
##     hud.gd     melee202's wrench gauge shook 3 px at 70 rad/s when the wrench swallowed a press. shake430 put the hull
##                meter's and boss bar's wobbles on the setting; this one was missed. The red tint still shows the
##                swallowed press with shake off (deutan dE 16, L* 83 -> 59).
##   SUBTITLES
##     audio_space  the Crew Chief's megaphone orders (chief_rally/weld/everybody/line/medic, 12 voiced lines) never
##                showed a subtitle. They now go up as CREW CHIEF lines (citizen / PA rank under subs322's rules) when
##                Vesk is within the megaphone's 60 m. The words are the ones art/voice_chief.py recorded.
## Checked and already covered (no change): rumble (every call goes through Pad.rumble -> rumble424, gated by VIBRATION),
## hit-stop (FX only), camera shake (FX.shake -> shake430), aim assist (target409 sits inside the assist gate).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y440")
const EYE_W := 4.0       # rad/s: reduced, the dying Crane Bot eye's pulse (a11y217's stun flicker rate)
const CHIEF_R := 60.0    # m: the megaphone's reach (audio_space chief_voice.max_distance)

static func calm() -> bool:
	return ON and Game.calm()

## death407.crane_eye: the sputter's rate
static func eye_w(w: float) -> float:
	return EYE_W if calm() else w

## death407.on_die: the eyes' last flick (en * 0.7 with flashing ON); reduced, no flick up
static func death_flick(full: float, low: float) -> float:
	return low if calm() else full

## env402_air: a lamp switched hard on / off; reduced, it eases through Game.glow
static func lamp(m: StandardMaterial3D, v: float) -> void:
	if m == null: return
	if calm(): Game.glow(m, v)
	else: m.emission_energy_multiplier = v

## hud.gd: a HUD wobble follows the Screen Shake setting (0 / 0.5 / 1)
static func shake_k() -> float:
	return clampf(float(Game.shake_scale), 0.0, 1.0) if ON else 1.0

## audio_space._chief_say: a subtitle for the Crew Chief's megaphone line `id` said at `pos`
const CHIEF := {
	"chief_rally_1": "RALLY! RALLY!", "chief_rally_2": "Rally up, crew!", "chief_rally_3": "Move it, move it!",
	"chief_weld_1": "Weld it! Weld it!", "chief_weld_2": "Get welding! Now!", "chief_weld_3": "Seal 'em in!",
	"chief_everybody_1": "EVERYBODY IN!", "chief_everybody_2": "All hands! Everybody in!",
	"chief_line_1": "Hold the line!", "chief_line_2": "Nobody gets past!",
	"chief_medic_1": "MEDIC! MEDIC!", "chief_medic_2": "Somebody tape me up!",
}
static var subs_sent := 0
static func chief_sub(id: String, pos: Vector3) -> void:
	if not ON or not CHIEF.has(id): return
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p) or p.global_position.distance_to(pos) > CHIEF_R: return
	subs_sent += 1
	Snd.line_started.emit(id, "crew chief", CHIEF[id])
