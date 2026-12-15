extends RefCounted
## shotid433: every weapon shot looks and sounds like it came from that gun. Off with `--no-shotid433`.
## Probe: shotid433_probe.gd (`--shotid433-probe=<tsv>`), summary tools/shotid433_sum.py.
##  - Colour: at V5 a gun turns gold (combat.weapon_color: flash, flash light, bolt, trail, bolt light), but two
##    effect layers kept the base colour: the Thump Lobber's bomb tail (fx59, green on a gold bomb) and the Scatter
##    Bloom's muzzle petals (fx59, pink round a gold flash). They now take the gun's colour.


static var ON := not OS.get_cmdline_user_args().has("--no-shotid433")

## the colour an effect layer should use for weapon `id` (its own base colour `base` below V5)
static func tint(id: String, base: Color) -> Color:
	if not ON or Game.combat == null or not Game.combat.has_method("weapon_color"): return base
	if Game.combat.level(id) < 5: return base
	return Game.combat.weapon_color(id)

