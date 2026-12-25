extends RefCounted
## l1130 (2026-12-25, `--no-l1130` = off, PC only): evacuees piled up by the bank vault's door. The townsfolk's floor map is made
## once, about 30 s into a level (clip231.gd, from every mesh in sight just then). Continue a save at the plaza's fight and the
## flash of every hit, shots, flying scrap and Dodger went into it as walls for good. In 2 of 8 fights that shut the plaza from
## side to side, and who was on the wrong side ran to the cell nearest the shuttle and stayed there, more and more of them.
## These branches under Main hold only things that come and go. Barricades and scrap in the level: t1128.gd
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1130") and Device.tier() == "pc"
const PASSING := [&"Combat", &"Fx59", &"DodgerDrone"]

## clip231._scan_step: leave this branch out?
static func passing(n: Node) -> bool:
	return ON and n.get_parent() == Game.main and n.name in PASSING
