extends RefCounted
## dshadow382: moving things keep their sun shadow while they are drawn (PC, Forward+). `--no-dshadow382` leaves it out;
## `--dshadow382-log` prints what was set; `--dshadow382-force` applies it on the compatibility renderer too (stills).
## Measured with dshadow382_probe.gd (`--dshadow382-probe`, story-auto run; numbers in the manager report):
##   CROWD  the panic crowd (panic/crowd.gd) stopped casting past SHADOW_D (36 m from Vesk) but stays drawn to SHOW_D
##          (105 m): on screen, people were shadowless 83% of the time, floating over the plaza and docks floors, and each
##          one's shadow switched off in plain view as Vesk walked away (27 pops in one run). On PC people now cast while they
##          are drawn (SHADOW_D = SHOW_D), so the shadow and the body leave together. Phones/browsers keep their own rule
##          (no crowd shadows on phones, 36 m x reach elsewhere).
## Cost: skinned crowd bodies 36-105 m away are drawn into the sun's 3rd/4th cascades (mean and peak in the report).
const Crowd := preload("res://scripts/level/panic/crowd.gd")

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-dshadow382"): return false
	if a.has("--dshadow382-force"): return true
	return RenderingServer.get_current_rendering_method() == "forward_plus" and not preload("res://scripts/device.gd").phone()

static func run(_L: Node) -> void:
	if not wanted(): return
	var was := Crowd.SHADOW_D
	if Crowd.SHADOW_D > 0.0: Crowd.SHADOW_D = maxf(Crowd.SHADOW_D, Crowd.SHOW_D + 1.0)
	if OS.get_cmdline_user_args().has("--dshadow382-log"):
		print("[dshadow382] crowd shadow distance %.0f -> %.0f m (shown to %.0f m)" % [was, Crowd.SHADOW_D, Crowd.SHOW_D])
