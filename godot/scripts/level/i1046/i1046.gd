extends RefCounted
## i1046 (2026-12-23, level 1, PC tier; `--no-i1046` = off): the loot crates are painted boards in a steel frame. A shot on the boards
## is a wooden thud and they burst into splinters, but they rang like steel underfoot (a671). Now a step on one is wood too.
## Existing sounds only; nothing per frame. Report: /mnt/project-files/manager/i1046/report.md
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i1046") and Device.tier() == "pc"
const CRATES := ["crate_small", "crate_large"]

## what a step on the prop kind `nm` sounds like; `was` is a671's answer
static func step(nm: String, was: String) -> String: return "wood" if ON and nm in CRATES else was
