extends RefCounted
## f1159 (2026-12-26, PC, `--no-f1159` = off): five passes that begin a moment after the level is built went on when the level had been
## thrown away meanwhile (a restart in its first frames): script errors from i659, g810, o729 and swing503, whose curbs were then missing
## from the next level, and from find526 a crash. They now stop. `L` is not typed: a freed node can't be given to a typed parameter.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1159") and preload("res://scripts/device.gd").tier() == "pc"

static func gone(L) -> bool:
	return ON and (not is_instance_valid(L) or not (L as Node).is_inside_tree())
