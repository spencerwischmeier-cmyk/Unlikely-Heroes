extends RefCounted
## first615 (2026-12-22): freezes in the first seconds after New Game and Continue left by the newest layers. `--no-first615`
## = as before.
##   stall584     the sky ferry's hull was drawn point by point 1 s into play (the biggest freeze left): drawn with the level now
##   bird513      the birds' shapes were drawn when the birds came, 5 s in: the same
##   jobs500      the snoop cams and the courier drone were drawn as the first of their jobs started: the same
##                (load614 keeps the first two on disk, so from the second launch on they cost nothing)
##   haze577      searched the whole level in one frame at 3 s and again at 18 s: spike498's walk, a slice a frame
##   plaza178     asks boot299's kept list of scatter groups
##   craft452     the far airships' lanes: the boxes near them, the bends and the first step were one tick, now three
##   life107      the head-turning layer of everyone near was set up in one frame: two people a frame
static var ON: bool = not OS.get_cmdline_user_args().has("--no-first615")
const Device := preload("res://scripts/device.gd")

## load312.at_title: the level is built, the title not drawn yet
static func shapes() -> void:
	if not ON or Device.tier() != "pc": return
	preload("res://scripts/level/bird513/bird513.gd").draw_all()
	preload("res://scripts/level/jobs500/jobs500.gd").draw_all()
	preload("res://scripts/level/o731/o731.gd").shapes()
	const HULL := "res://models/dockskit/dk_blimp.glb"        # life.gd's ferry
	if not ResourceLoader.exists(HULL): return
	var n: Node = (load(HULL) as PackedScene).instantiate()
	preload("res://scripts/level/stall584/stall584.gd").fit(n, "dk_blimp")
	n.free()
