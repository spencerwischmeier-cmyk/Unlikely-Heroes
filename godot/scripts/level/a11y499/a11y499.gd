extends RefCounted
## a11y499 (2026-12-22, `--no-a11y499` = off): accessibility gaps in the 12-22 layers. Report: manager/a11y499/report.md.
##   LARGE TEXT  the distance beside a City Run's pointer to an off-screen ring stayed at its NORMAL size (12.8 px at 720p)
##   CAPTIONS    a free-roam city PA plays from a speaker up to 95 m away but was captioned only within 60 m
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y499")

static func fs(normal: int) -> int: return A497.fs(normal) if ON else normal
static func pa_far() -> float: return 96.0 if ON else 60.0
