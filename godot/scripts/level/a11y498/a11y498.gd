extends RefCounted
## a11y498 (2026-12-22, `--no-a11y498` = off): a shut rail reads as shut without its colour.
## A level rail's line glowed as bright when locked (red) as when open (gold): both clip to near-white, so up close, where the
## halo on the start has faded out, only a faint tint told them apart (about dE 13 normally, 3-6 with a red-green deficiency).
## A locked line now glows low, the way cvd272 did for the Crane Bot's rail: lit = open, dim = shut.
## Report and the check of the other 12-22 cues: /mnt/project-files/manager/a11y498/report.md.
const C272 := preload("res://scripts/level/cvd272/cvd272.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y498")
const LIT := 3.0

## level_skyharbor.gd rail() and set_rail_locked(): how brightly the line glows
static func line_e(locked: bool) -> float:
	return C272.lock_e() if ON and locked else LIT
