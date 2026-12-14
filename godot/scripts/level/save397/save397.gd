extends RefCounted
## save397 (2026-12-14): the game could freeze for good while a level loaded after Quit to Title or a
## Continue. `--no-save397` turns both changes off.
## Why it froze:
##  - uisnd374_live.gd (PC only) lives on the scene root, so it outlives scene reloads. It kept every settings
##    HSlider it had ever hooked up, keyed by the slider object, and never dropped one. Each Quit to Title
##    frees those sliders and builds new ones, so the Dictionary filled up with freed objects.
##  - The static batcher (zzz_batcher.gd _referenced_nodes) walks the variables of every scripted node at each
##    level build, uisnd374's Dictionary included, with `for k in dict`. In Godot 4.7.2, once a new object takes
##    a freed key's memory address, that loop never ends (a 15-line headless repro of the
##    "free the sliders, make new ones, add them" pattern runs away by the second round). The main thread
##    spun right after "[late197] guards" (the next step of the build) and no frame came again.
##    Whether an address came back depended on allocation order, so it happened under heavy machine load and
##    late in a session (the save207 test froze in 1 of 4-5 runs, at a different reload each time).
## The fixes:
##  - uisnd374_live keys its sliders by instance id (never reused), and keeps only the sliders that exist now.
##    This also fixes a smaller bug: a new slider at a reused address counted as hooked up already, so after
##    Quit to Title it could drag in silence.
##  - The batcher reads a Dictionary through keys() (a plain list), so no other leftover object keys can trap it.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-save397")

## the keys to read a Dictionary by in a walk: its keys() list (safe with freed-object keys), or the
## Dictionary itself as before (with save397 off)
static func keys_of(d: Dictionary) -> Variant:
	return d.keys() if ON else d
