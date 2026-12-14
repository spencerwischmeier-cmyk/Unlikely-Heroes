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
## Two reload races of the same family, seen in the same logs (flake265's kind):
##  - cam220's camera-unit build waits between slices (hitch241) and went on with a level that Quit to Title had freed
##    ("find_children on a previously freed instance", cam293.stack_mm "Trying to cast a freed object"). It now
##    stops there, and cam293.stack_mm skips a freed piece too. Its static list was also
##    never rebuilt for the new level, so after a Quit to Title the later fights' camera had none of its extra units;
##    it now rebuilds for each new level.
##  - aniso366's deferred _take(n, level) ran after the reload had freed n: the engine refused the freed object for the
##    typed argument ("Error calling deferred method: 'GDScript::_take': Cannot convert argument 1 from Object to
##    Object", up to 120 lines a reload). The deferred call goes through take_later(), which checks first.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-save397")

## the keys to read a Dictionary by in a walk: its keys() list (safe with freed-object keys), or the
## Dictionary itself as before (with save397 off)
static func keys_of(d: Dictionary) -> Variant:
	return d.keys() if ON else d

## (reload races, flake265's family) a level a coroutine was building for is gone: freed, out of the tree, or no longer
## the one it started on. Untyped on purpose: a freed object can't be passed to a typed `Node` argument.
static func gone(level, level_id: int) -> bool:
	return not is_instance_valid(level) or not (level as Node).is_inside_tree() or level.get_instance_id() != level_id
