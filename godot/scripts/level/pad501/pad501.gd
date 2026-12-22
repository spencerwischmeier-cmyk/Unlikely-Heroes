extends RefCounted
## pad501 (2026-12-22): Gizmart's shop and bench with an action moved onto the d-pad. `--no-pad501` = off, PC only.
## The d-pad moves through both, and the actions bound to it fired as well: with JUMP or FIRE there one step down the list bought
## the part it landed on, with USE it left the shop, with WRENCH two steps re-tooled a weapon (its path given back, minus the fee).
## Now a step only steps: Cross buys and Circle leaves as always, and RE-TOOL takes another button, named on the bench.
## Probe: `--pad501-probe` (pad501_probe.gd) walks every menu on nine button layouts at both text sizes.
const Pad := preload("res://scripts/pad.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad501") and preload("res://scripts/device.gd").tier() == "pc"
const DPAD := ["b:11", "b:12", "b:13", "b:14"]
const TOOL := ["b:2", "b:3", "b:10", "b:9", "a:4", "a:5"]      # Square first, then the others the bench doesn't use

## is this press a step through the list?
static func step() -> bool:
	if not ON or not Pad.using: return false
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]: if Input.is_action_just_pressed(a): return true
	return false

## the row whose button re-tools while WRENCH sits on Cross, Circle or the d-pad ("" = none free, or off)
static func tool_row() -> String:
	if not ON: return ""
	for c in TOOL:
		for r in Pad.rows(): if r != "hook" and Pad.code(r) == c: return r      # (USE leaves the bench)
	return ""
