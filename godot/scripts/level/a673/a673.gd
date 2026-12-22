extends RefCounted
## a673 (2026-12-22): music handoffs after the boss and in free roam. Measured with music239's logger (a real Crane Bot
## kill through the outro into free roam, a walk through every area on a finished save) and `--a673-test` (Continue pressed
## on the real title screen). Report: /mnt/project-files/manager/a673/report.md.
##  - Continue started an area the save has already freed on its PANIC theme, and swapped it for the calm one a moment later:
##    the director learns what is calm from liberation.gd / end242.gd, which look at the save after the music has been picked.
##    The first pick now asks the save itself.
## Hook: one word in audio_director.gd _music_for. `--no-a673` = off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a673")
const AREAS := preload("res://scripts/systems/liberation.gd").AREAS

## the save says this area is free (its story zone is done, or the whole level is)
static func freed(a: String) -> bool:
	if not ON or OS.get_cmdline_user_args().has("--no-liberation"): return false
	return Game.is_complete("yard") or (AREAS.has(a) and Game.is_complete(AREAS[a].zone))
