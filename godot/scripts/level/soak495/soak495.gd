extends RefCounted
## soak495 (2026-12-21): long-session stability fixes. `--no-soak495` turns off the ones that change what is played:
##  - react167: a bounce pad's pop played on every frame its squash was over 0.9 (its "seen" table was keyed by the pad's
##    Dictionary, which Godot matches by contents) and the table kept an entry per frame. Now once a bounce.
##  - walla376: a pooled sound player that took over from a crowd cheer was moved onto the cheering citizen.
##  - dodgerctx405: after a Quit to Title + Continue its watch on hurt, fall, knockout, kill, find, checkpoint and calls was
##    gone for the session, so Dodger's reactions were no longer dropped when they came too late. The watch comes back now.
##  - walk154: the crate piles' set-aside boxes are freed when the level goes before its 3 s check.
##  - soak258_drop: id-only caches forget the ids of freed things when a level starts.
## Not behind the flag (same behaviour, safer keys): anim349, walla376, crowd123, vis268, ui56, plat173 and fix343_signs
## keyed tables by nodes; they use instance ids now.
static var ON := not OS.get_cmdline_user_args().has("--no-soak495")
